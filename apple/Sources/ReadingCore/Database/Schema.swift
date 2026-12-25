import GRDB

/// The local database's tables. It is a cache of the server plus the outbox,
/// so a migration that is hard to write may drop the tables and pull again
/// as long as the outbox is empty.
enum Schema {
    static func migrator() -> DatabaseMigrator {
        var migrator = DatabaseMigrator()
        migrator.registerMigration("v1") { db in
            try createTables(db)
            try createSearchIndex(db)
        }
        migrator.registerMigration("v2-lists") { db in try addLists(db) }
        migrator.registerMigration("v3-search-without-item-links") { db in try leaveItemLinksOutOfSearch(db) }
        // Every word in the search index, to correct typos against. A view of
        // the index: it stores nothing and needs no upkeep.
        migrator.registerMigration("v3-search-terms") { db in
            try db.execute(sql: "CREATE VIRTUAL TABLE searchTerm USING fts5vocab('searchIndex', 'row')")
        }
        return migrator
    }

    /// The scheme and host of links to items are left out of the index, or "item" would find every
    /// note and card with a link in it. In plain SQL: a function would have to be there for every build that
    /// opens the file. The ids stay, which nobody types.
    private static func leaveItemLinksOutOfSearch(_ db: Database) throws {
        let body = "new.url || ' ' || replace(coalesce(new.notes, ''), 'readinglist://item/', '')"
        let front = "replace(new.front, 'readinglist://item/', '')"
        let back = "replace(new.back, 'readinglist://item/', '')"
        try db.execute(
            sql: """
                DROP TRIGGER item_index_insert;
                DROP TRIGGER item_index_update;
                CREATE TRIGGER item_index_insert AFTER INSERT ON item BEGIN
                  INSERT INTO searchIndex(kind, entityId, itemId, title, body)
                  VALUES ('item', new.id, new.id, new.title, \(body));
                END;
                CREATE TRIGGER item_index_update AFTER UPDATE OF title, url, notes ON item
                WHEN old.title IS NOT new.title OR old.url IS NOT new.url OR old.notes IS NOT new.notes BEGIN
                  DELETE FROM searchIndex WHERE kind = 'item' AND entityId = old.id;
                  INSERT INTO searchIndex(kind, entityId, itemId, title, body)
                  VALUES ('item', new.id, new.id, new.title, \(body));
                END;
                DELETE FROM searchIndex WHERE kind = 'item'
                  AND entityId IN (SELECT id FROM item WHERE instr(notes, 'readinglist://item/') > 0);
                INSERT INTO searchIndex(kind, entityId, itemId, title, body)
                  SELECT 'item', id, id, title, url || ' ' || replace(notes, 'readinglist://item/', '')
                  FROM item WHERE instr(notes, 'readinglist://item/') > 0;

                DROP TRIGGER card_index_insert;
                DROP TRIGGER card_index_update;
                CREATE TRIGGER card_index_insert AFTER INSERT ON card BEGIN
                  INSERT INTO searchIndex(kind, entityId, itemId, title, body)
                  VALUES ('card', new.id, new.itemId, \(front), \(back));
                END;
                CREATE TRIGGER card_index_update AFTER UPDATE OF front, back, itemId ON card
                WHEN old.front IS NOT new.front OR old.back IS NOT new.back OR old.itemId IS NOT new.itemId BEGIN
                  DELETE FROM searchIndex WHERE kind = 'card' AND entityId = old.id;
                  INSERT INTO searchIndex(kind, entityId, itemId, title, body)
                  VALUES ('card', new.id, new.itemId, \(front), \(back));
                END;
                DELETE FROM searchIndex WHERE kind = 'card'
                  AND entityId IN (SELECT id FROM card WHERE instr(front || back, 'readinglist://item/') > 0);
                INSERT INTO searchIndex(kind, entityId, itemId, title, body)
                  SELECT 'card', id, itemId, replace(front, 'readinglist://item/', ''),
                    replace(back, 'readinglist://item/', '')
                  FROM card WHERE instr(front || back, 'readinglist://item/') > 0;
                """)
    }

    /// A list is an item with a kind, a colour and a place; `listItem` says
    /// which items are in it.
    private static func addLists(_ db: Database) throws {
        try db.alter(table: "item") { table in
            table.add(column: "kind", .text).notNull().defaults(to: "item")
            table.add(column: "color", .text)
            table.add(column: "position", .double)
        }
        try db.create(table: "listItem") { table in
            table.column("listId", .text).notNull()
            table.column("itemId", .text).notNull().indexed()
            table.primaryKey(["listId", "itemId"])
        }
    }

    private static func createTables(_ db: Database) throws {
        try db.create(table: "item") { table in
            table.primaryKey("id", .text)
            table.column("title", .text).notNull().defaults(to: "")
            table.column("url", .text).notNull().defaults(to: "")
            table.column("faviconUrl", .text)
            table.column("notes", .text)
            table.column("starred", .boolean).notNull().defaults(to: false)
            table.column("read", .boolean).notNull().defaults(to: false)
            table.column("readAt", .text)
            table.column("hiddenFromReview", .boolean).notNull().defaults(to: false)
            table.column("createdAt", .text).notNull()
            table.column("updatedAt", .text).notNull()
            // The notes and updatedAt the server last confirmed: the common
            // ancestor of a three-way merge.
            table.column("baseNotes", .text)
            table.column("baseUpdatedAt", .text)
        }
        try db.create(table: "card") { table in
            table.primaryKey("id", .text)
            table.column("itemId", .text).indexed()
            table.column("front", .text).notNull()
            table.column("back", .text).notNull()
            table.column("state", .text).notNull().defaults(to: "new")
            table.column("due", .text).notNull()
            table.column("interval", .integer).notNull().defaults(to: 0)
            table.column("easeFactor", .double).notNull().defaults(to: 2.5)
            table.column("reps", .integer).notNull().defaults(to: 0)
            table.column("lapses", .integer).notNull().defaults(to: 0)
            table.column("lastReviewedAt", .text)
            table.column("createdAt", .text).notNull()
            table.column("updatedAt", .text).notNull()
        }
        try db.create(table: "settings") { table in
            table.primaryKey("id", .integer)
            table.column("json", .text).notNull()
        }
        try db.create(table: "outbox") { table in
            table.autoIncrementedPrimaryKey("seq")
            table.column("kind", .text).notNull()
            table.column("entityId", .text).notNull().indexed()
            table.column("payload", .text).notNull()
            table.column("createdAt", .text).notNull()
            table.column("attempts", .integer).notNull().defaults(to: 0)
            table.column("lastError", .text)
        }
        try db.create(table: "meta") { table in
            table.primaryKey("key", .text)
            table.column("value", .text).notNull()
        }
    }

    /// One FTS5 table for items and cards, kept in step by triggers so no
    /// write path has to remember it. Items index title and (url + notes);
    /// cards index front and back.
    private static func createSearchIndex(_ db: Database) throws {
        try db.create(virtualTable: "searchIndex", using: FTS5()) { table in
            table.tokenizer = .unicode61(diacritics: .remove)
            table.prefixes = [2, 3]
            table.column("kind").notIndexed()
            table.column("entityId").notIndexed()
            table.column("itemId").notIndexed()
            table.column("title")
            table.column("body")
        }
        try db.execute(
            sql: """
                CREATE TRIGGER item_index_insert AFTER INSERT ON item BEGIN
                  INSERT INTO searchIndex(kind, entityId, itemId, title, body)
                  VALUES ('item', new.id, new.id, new.title, new.url || ' ' || coalesce(new.notes, ''));
                END;
                CREATE TRIGGER item_index_update AFTER UPDATE OF title, url, notes ON item
                WHEN old.title IS NOT new.title OR old.url IS NOT new.url OR old.notes IS NOT new.notes BEGIN
                  DELETE FROM searchIndex WHERE kind = 'item' AND entityId = old.id;
                  INSERT INTO searchIndex(kind, entityId, itemId, title, body)
                  VALUES ('item', new.id, new.id, new.title, new.url || ' ' || coalesce(new.notes, ''));
                END;
                CREATE TRIGGER item_index_delete AFTER DELETE ON item BEGIN
                  DELETE FROM searchIndex WHERE kind = 'item' AND entityId = old.id;
                END;
                CREATE TRIGGER card_index_insert AFTER INSERT ON card BEGIN
                  INSERT INTO searchIndex(kind, entityId, itemId, title, body)
                  VALUES ('card', new.id, new.itemId, new.front, new.back);
                END;
                CREATE TRIGGER card_index_update AFTER UPDATE OF front, back, itemId ON card
                WHEN old.front IS NOT new.front OR old.back IS NOT new.back OR old.itemId IS NOT new.itemId BEGIN
                  DELETE FROM searchIndex WHERE kind = 'card' AND entityId = old.id;
                  INSERT INTO searchIndex(kind, entityId, itemId, title, body)
                  VALUES ('card', new.id, new.itemId, new.front, new.back);
                END;
                CREATE TRIGGER card_index_delete AFTER DELETE ON card BEGIN
                  DELETE FROM searchIndex WHERE kind = 'card' AND entityId = old.id;
                END;
                """)
    }
}
