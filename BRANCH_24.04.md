# The 24.04 branch

Since 2026-12-15, `master` builds on Ubuntu 26.04. This branch stays on
Ubuntu 24.04: it takes every change from `master` except the move to 26.04.
Commit `84b3b85` "Move to Ubuntu 26.04" made that move, and `692f904`
reverts it on this branch.

## Updating from master
```
git fetch origin
git merge origin/master          # --no-edit keeps git's merge message
docker build -t ubdev:24.04 .    # check the 24.04 build before pushing
git push origin 24.04
```
`git pull --no-rebase origin master` does the fetch and the merge in one step.

Plain `git pull origin master` stops working as soon as `master` gets a new
commit. Until now this branch only ever fast-forwarded to `master`. Now it has
a commit `master` lacks (the revert), so the two have diverged, and with no
`pull.*` settings git refuses:
`fatal: Need to specify how to reconcile divergent branches.`
`--ff-only` refuses as well.

Never rebase this branch (`git pull --rebase`, or `pull.rebase` set to true).
Its commits are already on GitHub, and a rebase rewrites them.

## Merge conflicts
A merge conflicts where `master` changes a line the migration changed, or a
line right next to one:
- the `# Base Image` / `# Support` header and `FROM`
- the `# libnet1-dbg is not available in resolute` comment, which exists only
  on `master`

Resolve them the 24.04 way: the 24.04 header, `FROM ubuntu:24.04`, and no
resolute comment. Then build before pushing.

## Changes for only one release
- **26.04 only** (a package only 26.04 has, say): commit it on `master` by
  itself, and after merging it here, `git revert` it on this branch. It
  usually merges without a conflict; the 24.04 build is what catches one you
  missed.
- **24.04 only:** commit it directly on this branch.
- Never merge this branch into `master` or `26.04`: the revert would come
  along and undo the migration there.

## Images
CI builds and publishes `master` only. `ghcr.io/fullaxx/ubdev:latest` and
`:master` are 26.04 images now, so the README's `docker pull` gets 26.04.
Pushing this branch publishes nothing.
