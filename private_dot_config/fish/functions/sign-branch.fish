# Agents in cplt commit unsigned, since the sandbox blocks the ssh-agent socket.
# After review, re-sign the branch here, where Bitwarden's ssh-agent is reachable.
# Only commits since the fork point are rewritten, so the branch keeps its base
# and this never turns into a real rebase with conflicts.
function sign-branch -d "Sign the current branch's unsigned commits since it forked from a base"
    argparse 'm/max=!_validate_int --min 1' -- $argv
    or return 1

    # A wrong base can select most of the history, so refuse long ranges by default.
    set -l max_commits 20
    set -q _flag_max
    and set max_commits $_flag_max

    set -l base $argv[1]
    if test -z "$base"
        set base (git symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null)
        or set base main
    end

    set -l start (git merge-base HEAD $base)
    or return 1

    # Leave the signed commits before the first unsigned one alone. Everything after
    # it gets a new parent, so those must be re-signed even if they were signed.
    # Merges have no single "before", so those ranges are re-signed in full.
    if test (git rev-list --count --merges $start..HEAD) -eq 0
        for commit in (git rev-list --reverse $start..HEAD)
            git cat-file commit $commit | sed '/^$/q' | grep -q '^gpgsig'
            or break
            set start $commit
        end
    end

    set -l commits (git log --oneline $start..HEAD)
    set -l commit_count (count $commits)
    if test $commit_count -eq 0
        echo "sign-branch: no unsigned commits since $base"
        return 0
    end

    if test $commit_count -gt $max_commits
        echo "sign-branch: $commit_count commits to sign since $base, more than the limit of $max_commits" >&2
        echo "sign-branch: check the base, or pass --max $commit_count to sign them all" >&2
        return 1
    end

    printf '%s\n' $commits
    read -l -P "Sign these $commit_count commits since $base? [y/N] " answer
    string match -qi y -- $answer
    or return 1

    git rebase --force-rebase --rebase-merges --gpg-sign $start
    or return 1

    if git rev-parse --quiet --verify '@{upstream}' >/dev/null
        echo "sign-branch: commits were rewritten; if the branch was pushed, update it with git push --force-with-lease"
    end
end
