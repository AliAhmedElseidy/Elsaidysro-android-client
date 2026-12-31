# Manual monitoring workflow example

This is a documentation example only. It is not installed or scheduled. Copy and review it in the Android repository only after checking Actions settings and upstream read access. It produces proposed tracking files as an artifact for a human-reviewed documentation PR. It never writes to upstream repositories or merges changes.

~~~yaml
name: Review upstream references
on:
  workflow_dispatch:
  # Add a schedule only after approval and successful manual runs.
permissions:
  contents: read
jobs:
  observe:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - name: Prepare proposed observations
        run: |
          python3 - <<'PY'
          import datetime, json, pathlib, subprocess, tempfile
          from zoneinfo import ZoneInfo
          root = pathlib.Path("docs")
          out = pathlib.Path("proposed")
          out.mkdir(exist_ok=True)
          versions = json.loads((root / "SOURCE_VERSIONS.json").read_text())
          now = datetime.datetime.now(datetime.timezone.utc)
          riyadh = now.astimezone(ZoneInfo("Asia/Riyadh")).isoformat()
          history = (root / "UPDATE_CHECK_HISTORY.md").read_text()
          history += "\n## " + riyadh + "\n\n"
          for name in ("opensro", "jobsro"):
              source = versions["sources"][name]
              url = source["repository"] + ".git"
              ref = "refs/heads/" + source["branch"]
              def git(*args):
                  return subprocess.check_output(["git", *args], text=True).strip()
              head = git("ls-remote", url, ref).split()[0]
              previous = source.get("remote_head")
              with tempfile.TemporaryDirectory() as tmp:
                  git("init", "--bare", "-q", tmp)
                  git("-C", tmp, "fetch", "-q", "--depth=1", "--filter=blob:none", url, head)
                  stamp = git("-C", tmp, "show", "-s", "--format=%cI", "FETCH_HEAD")
                  paths = []
                  if previous and previous != head:
                      git("-C", tmp, "fetch", "-q", "--depth=1", "--filter=blob:none", url, previous)
                      paths = git("-C", tmp, "diff", "--no-renames", "--name-status", previous, head).splitlines()
              source.update(remote_head=head, previous_checked_commit=previous,
                            changed_since_previous_check=(head != previous if previous else None),
                            remote_commit_at=datetime.datetime.fromisoformat(stamp).astimezone(datetime.timezone.utc).isoformat(),
                            last_upstream_commit_at=datetime.datetime.fromisoformat(stamp).astimezone(datetime.timezone.utc).isoformat(),
                            reviewed=False, adapted=False, integrated=False, tested=False)
              (out / (name + "-paths.txt")).write_text("\n".join(paths) + "\n")
              history += name + ": " + str(previous) + " → " + head + ", " + str(len(paths)) + " changed paths. Review pending.\n\n"
          versions["last_checked_at"] = now.isoformat()
          versions["last_checked_at_riyadh"] = riyadh
          (out / "SOURCE_VERSIONS.json").write_text(json.dumps(versions, indent=2) + "\n")
          (out / "UPDATE_CHECK_HISTORY.md").write_text(history)
          PY
      - uses: actions/upload-artifact@v4
        with:
          name: proposed-source-observations
          path: proposed/
~~~

The example checks upstream refs only. The VPS local checkout and Android working tree need a separate local review. A changed path is a candidate for compatibility review, not a confirmed impact. If an old commit is unavailable after a rewrite, the job fails for manual investigation. The proposed files require review before replacing tracking files, and prior history entries must remain intact. A future PR-writing job would require separate authorization and a restricted Android-repository write permission. Do not enable automatic merging.
