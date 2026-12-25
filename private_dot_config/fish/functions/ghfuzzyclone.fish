# Fuzzy clone GitHub repository
function ghfuzzyclone -d "Fuzzy search and clone a GitHub repository from your account, orgs, and shared repos"
    argparse 'o/org=' 'r/refresh' 'h/help' -- $argv
    or return 1

    if set -q _flag_help
        echo "ghfuzzyclone [-o|--org ORG] [-r|--refresh]"
        echo
        echo "  Fuzzy search and clone a GitHub repo. Repos are cached under"
        echo "  \$XDG_CACHE_HOME/ghfuzzyclone/; use --refresh to update the cache."
        echo
        echo "  -o, --org ORG   scope the search to a single org instead of"
        echo "                  your account, orgs, and shared repos"
        echo "  -r, --refresh   refetch the repo list instead of using the cache"
        return 0
    end

    if not type -q fzf
        echo "ghfuzzyclone: fzf is not installed" >&2
        return 1
    end

    set -l scope all
    set -q _flag_org
    and set -l scope $_flag_org

    set -l cache_dir $XDG_CACHE_HOME/ghfuzzyclone
    set -l cache $cache_dir/$scope.tsv

    if set -q _flag_refresh; or not test -f $cache
        mkdir -p $cache_dir
        __ghfuzzyclone_refresh_cache $cache $scope $_flag_org
        or return 1
    end

    set -l repo (fzf --delimiter='\t' --with-nth=1 --preview 'echo {}' --preview-window 'down,3,wrap' \
            --header "Repo list fetched "(__ghfuzzyclone_age $cache)" · --refresh to update" <$cache \
        | awk '{print $1}')

    test -n "$repo"
    and gh repo clone $repo
end

# Print one "owner/name<TAB>description" line per repo. An empty org means
# your account, orgs, and shared repos.
function __ghfuzzyclone_fetch -a org
    if test -n "$org"
        gh repo list $org --limit 1000 --json nameWithOwner,description \
            --jq '.[] | "\(.nameWithOwner)\t\(.description // "")"'
    else
        # 100 is the API's maximum page size; the default of 30 makes the
        # fetch take three times as many sequential requests.
        gh api '/user/repos?affiliation=owner,organization_member,collaborator&per_page=100' --paginate \
            --jq '.[] | "\(.full_name)\t\(.description // "")"'
    end
end

# Fetch into a temp file and only replace the cache once the fetch succeeds,
# so an interrupted or failed fetch keeps the previous list instead of
# leaving an empty cache behind.
function __ghfuzzyclone_refresh_cache -a cache scope org
    set -l partial $cache.partial
    # gh's errors are held back until the progress line is finished, so they
    # don't get glued onto the end of it.
    set -l errors $cache.errors

    __ghfuzzyclone_fetch $org 2>$errors | tee $partial \
        | __ghfuzzyclone_count_lines "ghfuzzyclone: fetching $scope repos from GitHub:"
    set -l fetch_status $pipestatus[1]

    if test $fetch_status -ne 0
        cat $errors >&2
        rm -f $partial $errors
        echo "ghfuzzyclone: fetch failed, the cached repo list was left unchanged" >&2
        return 1
    end

    rm -f $errors
    mv $partial $cache
end

# Count lines from stdin, redrawing a single "<label> <count>" status line on
# stderr as each one arrives.
function __ghfuzzyclone_count_lines -a label
    set -l count 0
    printf '%s %d' $label $count >&2
    while read -l _line
        set count (math $count + 1)
        printf '\r%s %d' $label $count >&2
    end
    printf '\n' >&2
end

# Print how long ago a file was modified, e.g. "just now", "5m ago", "3d ago".
function __ghfuzzyclone_age -a file
    set -l seconds_per_minute 60
    set -l seconds_per_hour 3600
    set -l seconds_per_day 86400
    set -l age (path mtime --relative $file)

    if test $age -lt $seconds_per_minute
        echo "just now"
    else if test $age -lt $seconds_per_hour
        echo (math "floor($age / $seconds_per_minute)")"m ago"
    else if test $age -lt $seconds_per_day
        echo (math "floor($age / $seconds_per_hour)")"h ago"
    else
        echo (math "floor($age / $seconds_per_day)")"d ago"
    end
end
