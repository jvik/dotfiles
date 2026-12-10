# Agents in cplt commit unsigned, since the sandbox blocks the ssh-agent socket.
# After review, re-sign the branch here, where Bitwarden's ssh-agent is reachable.
# Only commits since the fork point are rewritten, so the branch keeps its base
# and this never turns into a real rebase with conflicts.
function sign-branch -d "Sign the current branch's commits since it forked from a base"
    set -l base $argv[1]
    if test -z "$base"
        set base (git symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null)
        or set base main
    end

    set -l fork_point (git merge-base HEAD $base)
    or return 1

    set -l commits (git log --oneline $fork_point..HEAD)
    if test (count $commits) -eq 0
        echo "sign-branch: no commits since $base"
        return 0
    end

    printf '%s\n' $commits
    read -l -P "Sign these "(count $commits)" commits since $base? [y/N] " answer
    string match -qi y -- $answer
    or return 1

    git rebase --force-rebase --rebase-merges --gpg-sign $fork_point
    or return 1

    if git rev-parse --quiet --verify '@{upstream}' >/dev/null
        echo "sign-branch: commits were rewritten; if the branch was pushed, update it with git push --force-with-lease"
    end
end
