import Foundation

// The languages the web app highlighted (highlight.js), plus Swift. Keywords
// include the literals (`true`, `nil`), which highlight.js coloured the same.

extension CodeLanguage {
    /// Every language with the names a fence may use for it.
    static let all: [(names: [String], language: CodeLanguage)] = [
        (["swift"], swift),
        (["c", "h"], c),
        (["cpp", "c++", "cc", "cxx", "hpp"], cpp),
        (["rust", "rs"], rust),
        (["zig"], zig),
        (["odin"], odin),
        (["go", "golang"], go),
        (["ocaml", "ml"], ocaml),
        (["java"], java),
        (["javascript", "js", "jsx", "mjs"], javascript),
        (["typescript", "ts", "tsx"], typescript),
        (["python", "py"], python),
        (["bash", "sh", "shell", "zsh"], bash),
        (["json", "jsonc"], json),
        (["html", "xml", "svg"], html),
        (["css"], css),
        (["sql", "postgres", "postgresql"], sql),
        (["markdown", "md"], markdown),
        (["yaml", "yml"], yaml),
        (["latex", "tex", "math"], latex),
    ]

    static let swift = CodeLanguage(
        keywords: words(
            """
            associatedtype class deinit enum extension fileprivate func import init inout internal let open
            operator private precedencegroup protocol public rethrows static struct subscript typealias var
            break case catch continue default defer do else fallthrough for guard if in repeat return throw
            switch where while as async await is throws try any some actor nonisolated isolated consuming
            borrowing sending mutating nonmutating lazy weak unowned override final required convenience
            dynamic indirect optional get set willSet didSet macro package self Self super true false nil
            """),
        lineRules: slashComments,
        blockComments: [nestedCComment],
        strings: [StringRule("\"\"\"", multiline: true), doubleQuoted],
        directivePrefixes: at.union(hash))

    static let c = CodeLanguage(
        keywords: cKeywords,
        types: cTypes,
        lineRules: slashComments,
        blockComments: [cComment],
        strings: [doubleQuoted],
        charLiterals: true,
        directivePrefixes: hash)

    static let cpp = CodeLanguage(
        keywords: cKeywords.union(
            words(
                """
                and asm catch class concept consteval constexpr constinit const_cast co_await co_return
                co_yield decltype delete dynamic_cast explicit export friend mutable namespace new noexcept
                not operator or private protected public reinterpret_cast requires static_cast template this
                throw try typeid typename using virtual xor override final
                """)),
        types: cTypes.union(words("string wchar_t char8_t char16_t char32_t")),
        lineRules: slashComments,
        blockComments: [cComment],
        strings: [doubleQuoted],
        charLiterals: true,
        directivePrefixes: hash)

    private static let cKeywords = words(
        """
        auto break case const continue default do else enum extern for goto if inline register restrict
        return sizeof static struct switch typedef union volatile while alignas alignof static_assert
        thread_local typeof constexpr true false NULL nullptr
        """)

    private static let cTypes = words(
        """
        char double float int long short signed unsigned void bool size_t ssize_t ptrdiff_t intptr_t
        uintptr_t int8_t int16_t int32_t int64_t uint8_t uint16_t uint32_t uint64_t _Bool FILE
        """)

    static let rust = CodeLanguage(
        keywords: words(
            """
            as async await break const continue crate dyn else enum extern fn for if impl in let loop match
            mod move mut pub ref return self Self static struct super trait type unsafe use where while
            union macro_rules yield true false
            """),
        types: words("i8 i16 i32 i64 i128 isize u8 u16 u32 u64 u128 usize f32 f64 bool char str"),
        lineRules: slashComments,
        blockComments: [nestedCComment],
        strings: [StringRule("\"", multiline: true)],
        charLiterals: true)

    static let zig = CodeLanguage(
        keywords: words(
            """
            addrspace align allowzero and anyframe anytype asm async await break callconv catch comptime
            const continue defer else enum errdefer error export extern fn for if inline linksection noalias
            noinline nosuspend opaque or orelse packed pub resume return struct suspend switch test
            threadlocal try union unreachable usingnamespace var volatile while true false null undefined
            """),
        types: words(
            """
            i8 i16 i32 i64 i128 isize u8 u16 u32 u64 u128 usize f16 f32 f64 f80 f128 bool void noreturn
            type anyerror anyopaque comptime_int comptime_float c_int c_uint c_long c_ulong c_char
            """),
        // `\\` starts a line of a multiline string.
        lineRules: slashComments + [LineRule("\\\\", kind: .string)],
        strings: [doubleQuoted],
        charLiterals: true,
        directivePrefixes: at)

    static let odin = CodeLanguage(
        keywords: words(
            """
            package import proc struct enum union bit_set bit_field map matrix dynamic distinct using if
            else when for in not_in do switch case break continue fallthrough return defer cast transmute
            auto_cast or_else or_return or_break or_continue where foreign context nil true false
            """),
        types: words(
            """
            int uint i8 i16 i32 i64 i128 u8 u16 u32 u64 u128 uintptr f16 f32 f64 complex64 complex128
            bool b8 b16 b32 b64 string cstring rawptr rune byte any typeid
            """),
        lineRules: slashComments,
        blockComments: [nestedCComment],
        strings: [doubleQuoted, StringRule("`", multiline: true, escapes: false)],
        charLiterals: true,
        directivePrefixes: at.union(hash))

    static let go = CodeLanguage(
        keywords: words(
            """
            break case chan const continue default defer else fallthrough for func go goto if import
            interface map package range return select struct switch type var true false nil iota
            """),
        types: words(
            """
            bool byte complex64 complex128 error float32 float64 int int8 int16 int32 int64 rune string
            uint uint8 uint16 uint32 uint64 uintptr any
            """),
        lineRules: slashComments,
        blockComments: [cComment],
        strings: [doubleQuoted, StringRule("`", multiline: true, escapes: false)],
        charLiterals: true,
        // Capitalised names in Go are exported functions and values as often as types.
        capitalizedTypes: false)

    static let ocaml = CodeLanguage(
        keywords: words(
            """
            and as assert asr begin class constraint do done downto else end exception external false for
            fun function functor if in include inherit initializer land lazy let lor lsl lsr lxor match
            method mod module mutable new nonrec object of open or private rec sig struct then to true try
            type val virtual when while with
            """),
        types: words("int float bool char string unit list array option ref bytes exn result"),
        blockComments: [BlockComment("(*", "*)", nests: true)],
        strings: [StringRule("\"", multiline: true)],
        charLiterals: true)

    static let java = CodeLanguage(
        keywords: words(
            """
            abstract assert break case catch class const continue default do else enum extends final
            finally for goto if implements import instanceof interface native new package private protected
            public return static strictfp super switch synchronized this throw throws transient try volatile
            while var record sealed permits yield true false null
            """),
        types: words("boolean byte char double float int long short void"),
        lineRules: slashComments,
        blockComments: [cComment],
        strings: [StringRule("\"\"\"", multiline: true), doubleQuoted],
        charLiterals: true,
        directivePrefixes: at)
}
