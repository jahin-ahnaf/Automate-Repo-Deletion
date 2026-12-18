# Automate Repo Deletion

A CLI tool to automate GitHub repository deletion.

Easily clean up unfinished, temporary, and abandoned projects with an interactive terminal interface.


## Get Started

1. **Install GitHub CLI.** (The following command is for Fedora.)
   ```bash
   sudo dnf install gh
   ```

2. **Authenticate with your GitHub account.**
   ```bash
   gh auth login
   ```

3. **Enable repository deletion permission.**
   ```bash
   gh auth refresh -s delete_repo
   ```

4. **Clone the repository, navigate into the directory, and make the script executable.**
   ```bash
   git clone https://github.com/jahin-ahnaf/AutomateRepoDeletion.git
   cd AutomateRepoDeletion
   chmod +x ./deleteRepo.sh
   ```

5. **Run the script.**
   ```bash
   ./deleteRepo.sh
   ```


## Usage

Your repositories will appear one by one, starting with the most recently updated.

- `Y` / `y` — Delete the repository.
- `N` / `n` — Skip the repository.
- `Q` / `q` — Quit the deletion process.

Once the process finishes, the tool displays a summary of deleted, skipped, and failed repositories.

**Note:** Repository deletion is permanent. Make sure you review each repository before confirming its deletion.


## Contributions

Contributions are welcome! If you encounter a bug, have a feature request, or want to improve the project, feel free to contribute.

- **Issues:** Before opening an issue, check whether a similar one already exists. Provide a clear description of the problem or feature request, along with relevant details.
- **Pull Requests:** Fork the repository, create a new branch for your changes, and submit a pull request with a clear description of what you've changed and why.

Please keep contributions focused and follow the existing coding style.

Thank you for helping improve the tool!
