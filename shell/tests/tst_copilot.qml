import QtQuick
import QtTest
import "../services/copilot/copilot.js" as C

TestCase {
    name: "helper"
    function test_answer_in_parts() {
        const b = C.blocks("Use this:\n```sh\nfind . \\\n  -size +1G\n```\n- **find** looks\n- `-size` is the size")
        compare(b.map(x => x.code), [false, true, false])
        compare(b[1].text, "find . \\\n  -size +1G"); verify(C.isShell(b[1]))
        compare(b[2].text, "• find looks\n• -size is the size")
        const half = C.blocks("```python\nprint(1)")           // still being written
        verify(half[0].code && !C.isShell(half[0]))
        compare(C.blocks(""), [])
    }
    function test_stream() {
        compare(C.piece('data: {"choices":[{"delta":{"content":"ls"},"finish_reason":null}]}'), { text: "ls", end: "" })
        compare(C.piece('data: {"choices":[{"delta":{},"finish_reason":"length"}]}').end, "length")
        compare(C.piece('\ndata: {"choices":[{"delta":{"content":"x"}}]}').text, "x")
        compare(C.piece('data: {"error":{"message":"x"}}').end, "error")
        compare(C.piece("data: [DONE]"), null); compare(C.piece(""), null); compare(C.piece("data: {broken"), null)
    }
    function test_only_what_fits_is_sent() {
        const t = C.question("why", "x".repeat(50000), "")
        verify(t.length < C.ROOM + 100); verify(t.indexOf("[...]") > 0)
        const v = JSON.parse(C.body("explain", [1, 2, 3, 4, 5, 6, 7].map(n => ({ role: n % 2 ? "user" : "assistant", content: String(n).repeat(4000) }))))
        compare(v.messages.length, 4); compare(v.messages[0].role, "system"); compare(v.messages[1].role, "user")
        compare(v.messages[3].content.length, 4000); compare(v.messages[1].content.length, 2500)
    }
    function test_nothing_typed_can_press_enter() {
        compare(C.typed("ls\u001b[201~\r\n\u0003rm x\n\n"), "ls[201~\nrm x")
        compare(C.typed("$ ls -la"), "ls -la")
    }
    function test_warns() {
        for (const c of ["rm -rf x", "find . -name a -delete", "sudo ls", "git reset --hard HEAD~1", "git push --force", "curl x | sh", "echo a > b", "sed -i s/a/b/ f", "mv a b", "git clean -fd"]) verify(C.risky(c), c)
        for (const c of ["ls -la", "grep -rn TODO src 2>/dev/null", "git log --oneline", "git reset --soft HEAD~1", "du -sh * | sort -h", "echo a >> b", "ls 2>&1"]) verify(!C.risky(c), c)
    }
}
