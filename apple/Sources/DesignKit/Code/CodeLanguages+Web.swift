import Foundation

extension CodeLanguage {
    static let javascript = CodeLanguage(
        keywords: javascriptKeywords,
        lineRules: slashComments,
        blockComments: [cComment],
        strings: javascriptStrings,
        directivePrefixes: at)

    static let typescript = CodeLanguage(
        keywords: javascriptKeywords.union(
            words(
                """
                abstract as asserts declare enum implements infer interface is keyof namespace override
                private protected public readonly satisfies type unique
                """)),
        types: words("any bigint boolean never number object string symbol unknown void"),
        lineRules: slashComments,
        blockComments: [cComment],
        strings: javascriptStrings,
        directivePrefixes: at)

    private static let javascriptKeywords = words(
        """
        async await break case catch class const continue debugger default delete do else export extends
        finally for from function get if import in instanceof let new of return set static super switch
        this throw try typeof var void while with yield true false null undefined
        """)

    private static let javascriptStrings = [
        doubleQuoted, StringRule("'"), StringRule("`", multiline: true),
    ]

    static let python = CodeLanguage(
        keywords: words(
            """
            and as assert async await break class continue def del elif else except finally for from global
            if import in is lambda nonlocal not or pass raise return try while with yield match case self
            True False None
            """),
        types: words("int float str bool list dict set tuple bytes object type complex frozenset"),
        lineRules: [LineRule("#")],
        strings: [
            StringRule("\"\"\"", multiline: true), StringRule("'''", multiline: true), doubleQuoted,
            StringRule("'"),
        ],
        directivePrefixes: at)

    static let bash = CodeLanguage(
        keywords: words(
            """
            if then else elif fi case esac for select while until do done in function time return exit
            break continue true false
            """),
        // Builtins, coloured as types the way highlight.js did.
        types: words(
            "echo printf cd read eval exec test source alias export local declare readonly unset shift trap"),
        lineRules: [LineRule("#", afterSpace: true)],
        strings: [StringRule("\"", multiline: true), StringRule("'", multiline: true, escapes: false)],
        capitalizedTypes: false)

    static let json = CodeLanguage(
        keywords: words("true false null"),
        lineRules: slashComments,
        blockComments: [cComment],
        strings: [doubleQuoted],
        capitalizedTypes: false)

    static let html = CodeLanguage(
        blockComments: [BlockComment("<!--", "-->")],
        // Only double quotes: an apostrophe in text would otherwise colour the rest of the line.
        strings: [doubleQuoted],
        capitalizedTypes: false,
        hyphenatedWords: true,
        tagNames: true)

    static let css = CodeLanguage(
        keywords: words("inherit initial unset revert none auto important"),
        blockComments: [cComment],
        strings: [doubleQuoted, StringRule("'")],
        directivePrefixes: at.union(hash),
        capitalizedTypes: false,
        hyphenatedWords: true,
        keysBeforeColon: true)

    static let sql = CodeLanguage(
        keywords: words(
            """
            select from where and or not insert into values update set delete create table drop alter add
            column index view as join inner left right outer full cross on group by order having limit
            offset union all distinct case when then else end is null like ilike in between exists primary
            key foreign references default unique check constraint begin commit rollback transaction with
            returning asc desc true false if replace trigger function procedure return returns declare
            grant revoke cascade using over partition
            """),
        types: words(
            """
            int integer bigint smallint serial bigserial text varchar char boolean bool date time timestamp
            timestamptz numeric decimal real float double uuid jsonb json bytea interval
            """),
        lineRules: [LineRule("--")],
        blockComments: [cComment],
        strings: [StringRule("'", multiline: true, escapes: false), StringRule("\"", escapes: false)],
        capitalizedTypes: false,
        caseInsensitive: true)

    static let markdown = CodeLanguage(
        lineRules: [
            LineRule("#", kind: .keyword, atLineStart: true), LineRule(">", atLineStart: true),
        ],
        strings: [StringRule("`", escapes: false)],
        capitalizedTypes: false)

    /// Also `$$` math blocks, which are LaTeX.
    static let latex = CodeLanguage(
        lineRules: [LineRule("%")],
        capitalizedTypes: false,
        backslashCommands: true)

    static let yaml = CodeLanguage(
        keywords: words("true false null yes no on off"),
        lineRules: [LineRule("#", afterSpace: true)],
        strings: [doubleQuoted, StringRule("'", escapes: false)],
        capitalizedTypes: false,
        hyphenatedWords: true,
        keysBeforeColon: true)
}
