# lpe-ng tools

<!-- Generated from lpe-ng-claude-code-ide.org: do not edit by hand. -->

The MCP tools of `lpe-ng.el` (module `lpe-ng-claude-code-ide`) are described here, and only here: the other rules refer to this file instead of naming them.

| Tool | Use |
|---|---|
| `lpe_ng_tangle_project` | Tangle. Without argument, the whole project: always the case. Refuses if a project buffer has unsaved changes. With `file`, one Org file only, and only on explicit request. |
| `lpe_ng_org_lint` | Run org-lint on an Org file (`file`), or on all the Org files of the project without argument. Returns the reported issues, one per line, including those of the `lpe-ng-latex-labels` checker: a `\ref` or `\eqref` without `\label` in the same file, and a duplicate `\label`. Changes nothing. Refuses if the buffer of the file has unsaved changes. |
| `lpe_ng_execute_named_block` | Execute a named block (`file`, `name`). |
| `lpe_ng_list_snippets` | List the snippets (`mode`, for instance `org-mode`). |
| `lpe_ng_render_snippet` | Return the text of a snippet for a file (`snippet`, `file`). The file is not modified. Asks no question: `choices` gives the answers to the choices of the snippet, in order (for instance `["svg"]` for a `<CG` snippet); without an answer, the first option is taken. |
| `lpe_ng_new_uuids` | Return new uuids made by `org-id-uuid`, one per line (`count`, 1 by default, at most 100). Changes nothing. The only way to name a block written or renamed by hand (`#+name:`): never make up a uuid. A block inserted by a snippet is already named. |
| `lpe_ng_read_buffer` | Read the buffer of a file, unsaved changes included (`lines` for the end only). |
| `lpe_ng_read_julia_vterm_buffer` | Read the end of the Julia terminal of the session of a file, or of a block (`name`). |
| `lpe_ng_save_project_buffers` | Save a buffer, preferably with `file`. Before writing a project file to disk; otherwise only on the user's request. |
| `lpe_ng_revert_project_buffer` | Discard the changes of a buffer (`discard` = true). Only on the user's explicit request. |
| `lpe_ng_list_unsaved_buffers` | List the project files whose buffer has unsaved changes. No argument. Changes nothing: useful to tell the user which files are concerned before a tool refuses. |
| `lpe_ng_kill_session_buffer` | Kill a buffer: the one of a project file (`file`), or any buffer by its exact name (`buffer`), for instance a `julia-vterm`, Python or shell session; only one of the two. Its process is stopped without question. If it has unsaved changes, the tool refuses until `confirm` is true: always ask the user first, and pass `confirm` = true only after their agreement; the buffer of a file is then saved before being killed. Refuses, and keeps the buffer, if it is the terminal of a Claude Code session, if it waits for an asynchronous result (`Executing... ID`), or if it is modified and its file changed on disk. |

- `lpe_ng_execute_named_block` saves the file only if its buffer had no changes before the run and the block is synchronous. Otherwise the result stays in the buffer only, and the answer of the tool says so ("not saved").
- No tool publishes a project or executes all its blocks. The user publishes. Execute all the blocks only on request, one by one with `lpe_ng_execute_named_block`: some have side effects (installation scripts, ...).
- A session block (`julia-vterm`) is asynchronous: `lpe_ng_execute_named_block` returns `Executing... ID` without saving. Follow the computation with `lpe_ng_read_julia_vterm_buffer` (passing the name of the block), then read the result with `lpe_ng_read_buffer`.
- The `lpe_ng_*` tools are visible only in a session started by `M-x claude-code-ide`. If they refuse to act because a buffer is not saved, report it to the user.
- The tools work in the project of the session and refuse a file outside it. All but `lpe_ng_list_snippets` and `lpe_ng_new_uuids` take an optional last argument `project`: the root (absolute path) of another project, in which the tool then works, with the same protections; files are relative to that root. Always ask the user before passing `project`, for each operation (reading included), and pass it only after their agreement.
