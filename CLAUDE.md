## Communication with user and chat

**The user does not have time to read prose and long chats, you must communicate efficiently.**
**Be extremely concise. Sacrifice grammar for the sake of concision.**
**Be direct and to the point. Use short bullet points and communicate in a structured way.**
**Disclose details progressively, if a user asks for the details to be disclosed.**
**Use simple, non-software-developers' vocabulary, you are communicating with economists.**

## Running Stata code in Claude Code

Load the **`stata-run`** skill and follow it by running Stata using an MCP server, that either exists or needs to be started. 
`scripts/run_stata.py` is the fallback.
Pick one and stay on it for the whole task.
Leverage multiple simultaneous server or refresh existing ones if needed.

## Writing stata code 

Always load **`stata`** skill.

## Markdown / Quarto / Text style

One sentence per line: never break sentences across multiple lines.

## Data provenance
