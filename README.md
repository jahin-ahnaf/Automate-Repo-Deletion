# Automate Repo Deletion (`grm`)

A CLI tool to automate GitHub repository management: delete repositories, change repository visibility (public/private), and log out of the GitHub CLI.

Use the interactive terminal menu or one-line commands with flags.

## Features

- Numbered repository list with visibility status
- Select repositories by ID (`1`, `1,3,5`, `2-4`) or select all (`all`)
- Delete one, several, or all repositories with safety confirmations
- Change repository visibility between public and private
- Log out of the GitHub CLI
- Command-line flags for efficient one-line execution
- Version flag: `grm --version` prints `v1.0.0`
- Installed as a global `grm` command via symlink

## Requirements

- Bash 4+
- [GitHub CLI (`gh`)](https://cli.github.com/)
- An authenticated GitHub account
- `delete_repo` scope for repository deletion; `repo` scope for visibility changes

## Setup

1. **Install GitHub CLI.** (The following command is for Fedora.)
   ```bash
   sudo dnf install gh
   ```

2. **Authenticate with your GitHub account.**
   ```bash
   gh auth login
   ```

3. **Enable required permissions.**
   ```bash
   gh auth refresh -s delete_repo
   gh auth refresh -s repo
   ```
   The first command allows repository deletion. The second ensures visibility changes are permitted (the `repo` scope is normally included during login).

4. **Clone the repository, navigate into the directory, and make the scripts executable.**
   ```bash
   git clone https://github.com/jahin-ahnaf/AutomateRepoDeletion.git
   cd AutomateRepoDeletion
   chmod +x ./deleteRepo.sh ./install.sh
   ```

5. **Install the `grm` command.**
   ```bash
   ./install.sh
   ```
   This creates a symlink at `~/.local/bin/grm` pointing to `deleteRepo.sh`. To install elsewhere:
   ```bash
   PREFIX=/usr/local/bin ./install.sh
   ```
   If `~/.local/bin` is not in your `PATH`, add it to your shell profile:
   ```bash
   export PATH="$HOME/.local/bin:$PATH"
   ```

6. **Verify the installation.**
   ```bash
   grm --version
   # GitHub Repository Manager v1.0.0
   ```
   You can still run the script directly as `./deleteRepo.sh` without installing it.

## Interactive Usage

Run:

```bash
grm
```

You will see your repositories as a numbered table with their visibility, followed by a menu:

```text
1) Delete repositories
2) Change repository visibility
3) Log out
4) Refresh repository list
5) Quit
```

### Selecting repositories by ID

When prompted for repository IDs, you can enter:

| Input | Meaning |
| --- | --- |
| `1` | Repository #1 |
| `1,3,5` | Repositories #1, #3, and #5 |
| `2-4` | Repositories #2 through #4 |
| `1,4-6` | Combine individual IDs and ranges |
| `all` | All repositories |

Whitespace is ignored (so `1, 3-5` works), and duplicate IDs are ignored.

### Deleting repositories

- Enter the IDs to delete, review the selected repository list, then confirm with `y` or cancel with `n` (anything else also cancels).
- When deleting **all** repositories (more than one), the tool requires you to type `DELETE ALL` exactly to confirm.
- After deletion, the repository list is refreshed automatically so IDs stay current.

### Changing repository visibility

- Select the repository IDs, then enter `public` or `private`.
- Repositories that already have the requested visibility are skipped.
- Confirmation is required before changes are applied.
- Visibility changes can have consequences (for example losing stars/watchers or detaching public forks). See [GitHub's visibility documentation](https://docs.github.com/repositories/managing-your-repositorys-settings-and-features/managing-repository-settings/setting-repository-visibility).

### Logging out

- Choose option `3` and confirm. This runs `gh auth logout` and removes your local GitHub CLI credentials.
- **Note:** Local logout does not revoke authentication tokens. To revoke tokens, visit [GitHub Applications](https://github.com/settings/applications).

At the end of an operation, a summary shows the number of repositories deleted/changed, skipped, and failed.

## Command-Line Usage

```bash
grm [OPTIONS]
```

| Option | Description |
| --- | --- |
| `-l`, `--list` | List repositories with IDs and visibility |
| `-i`, `--id <selector>` | Select repositories: `1`, `1,3,5`, `2-4`, or `all` |
| `--select-all` | Select all repositories (same as `--id all`) |
| `-d`, `--delete` | Delete selected repositories |
| `-p`, `--privacy <public\|private>` | Change visibility of selected repositories |
| `--logout` | Log out of the GitHub CLI |
| `-y`, `--yes` | Skip confirmation prompts (required in non-interactive mode) |
| `-h`, `--help` | Show help |
| `-v`, `--version` | Show version (`v1.0.0`) |

### Examples

```bash
# List repositories with their IDs and visibility
grm --list

# Delete repositories #1, #3, #4, and #5 (prompts for confirmation)
grm --id 1,3-5 --delete

# Delete all repositories without prompts (for scripts)
grm --select-all --delete --yes

# Make repository #2 private (prompts for confirmation)
grm --id 2 --privacy private

# Make repositories #1 through #3 public without prompts
grm --id 1-3 --privacy public --yes

# Log out of GitHub CLI
grm --logout

# Check version
grm --version
```

### Confirmation behavior

- In a terminal, deletion, visibility changes, and logout ask for confirmation.
- Deleting all repositories (more than one) requires typing `DELETE ALL` unless `--yes` is provided.
- In non-interactive mode (no terminal attached), destructive or state-changing actions are refused unless `--yes` is passed. This prevents accidental changes in scripts and pipelines.
- Only one action (`--list`, `--delete`, `--privacy`, or `--logout`) can be specified per invocation.
- `--delete` and `--privacy` require either `--id <selector>` or `--select-all`.

## Notes and Safety

- **Repository IDs are session-relative.** IDs correspond to the current table position from `gh repo list`. Deleting repositories or creating/updating repositories can shift the numbering. Run `grm --list` first when using IDs in a one-line command.
- **Repository deletion is permanent.** Review each repository before confirming deletion. Use `--yes` only when you are certain.
- **Visibility changes can have side effects.** Review [GitHub's documentation](https://docs.github.com/repositories/managing-your-repositorys-settings-and-features/managing-repository-settings/setting-repository-visibility) before changing a repository from public to private or vice versa.
- **Logout is local.** Tokens are not revoked by `gh auth logout`.

## Contributions

Contributions are welcome! If you encounter a bug, have a feature request, or want to improve the project, feel free to contribute.

- **Issues:** Before opening an issue, check whether a similar one already exists. Provide a clear description of the problem or feature request, along with relevant details.
- **Pull Requests:** Fork the repository, create a new branch for your changes, and submit a pull request with a clear description of what you've changed and why.

Please keep contributions focused and follow the existing coding style.

Thank you for helping improve the tool!
