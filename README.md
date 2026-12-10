# dotfiles

Various useful configuration files

## PowerShell git prompt

Add to `$PROFILE` (before tools that wrap the prompt, such as zoxide):

```powershell
$PowerShellPromptShowGit = $true  # set to $false to hide git info
. "$HOME\dotfiles\powershell\prompt.ps1"
```
