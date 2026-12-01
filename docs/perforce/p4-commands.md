# Perforce (p4) Command Reference

## Workspace / Server Info

```powershell
p4 info                                   # server, user, client name, root, stream
p4 client -o                              # full workspace spec (view, root, stream)
p4 branch -o Release-1.2                  # show branch spec view
```

## Streams

```powershell
p4 switch                                 # show current stream
p4 -ztag -F %Stream% client -o            # same, via client spec (-ztag required for -F)
p4 switch -l                              # list available streams
p4 switch Release-1.2                     # switch workspace to another stream
p4 sync                                   # after switching, sync the workspace
p4 switch -r mainline                     # switch, discarding opened files
p4 client -s -S //streamsDepot/mainline   # switch via client spec
```

## Sync

```powershell
p4 sync                                   # sync whole workspace
p4 sync //streamsDepot/mainline/fmt-12.2.1/...
```

## Pending Changes

```powershell
p4 opened                                 # files currently open
p4 changes -s pending -c <client>         # pending changelists
p4 revert //...                           # revert all opened files
p4 shelve -c <CL>                         # shelve a changelist
```

## Merge / Integrate (Release-1.2 -> mainline)

Workspace must be on the **target** stream (mainline), otherwise:
`No target file(s) in both client and branch view`.

```powershell
p4 switch mainline
p4 sync

# Using branch spec (reverse direction with -r)
p4 integrate -r -b Release-1.2 "//streamsDepot/Release-1.2/fmt-12.2.1/.specstory/...@30,@30"

# Or stream-to-stream (if mainline is the parent of Release-1.2)
p4 merge -S //streamsDepot/Release-1.2 -r

p4 resolve -am                            # auto-merge
p4 resolve                                # interactive for remaining conflicts
p4 submit -d "Merge .specstory @30 from Release-1.2 to mainline"
```

## Status / Modified Files (like `git status`)

```powershell
p4 status ...                             # unopened adds/edits/deletes (preview of reconcile)
p4 opened                                 # files already opened in a changelist
p4 diff -se ...                           # unopened files modified locally
p4 diff -sd ...                           # unopened files missing locally (deleted)
p4 diff -sa ...                           # opened files that differ from depot
p4 diff -du <file>                        # unified diff of an opened file
p4 diff2 <file>#head <file>#have          # compare depot head vs synced revision
p4 have ...                               # revisions synced to workspace
p4 sync -n ...                            # preview files out of date with depot
p4 fstat -Olp <file>                      # detailed file state (action, rev, local path)
```

## Add / Open Files (before submit)

```powershell
p4 add <file>                             # open a new file for add
p4 add -d ...                             # add all new files under current dir (-d: also re-add deleted)
p4 edit <file>                            # open an existing file for edit
p4 delete <file>                          # open a file for delete
p4 move <old> <new>                       # rename/move (file must be opened for edit first)
p4 reconcile ...                          # detect adds/edits/deletes made offline and open them
p4 reconcile -n ...                       # preview only
p4 change                                 # create a numbered changelist (opens editor)
p4 reopen -c <CL> //...                   # move opened files into changelist <CL>
p4 diff                                   # diff opened files against depot
p4 opened                                 # verify what will be submitted
```

## Submit

```powershell
p4 submit -d "description"                # submit default changelist
p4 submit -c <CL>                         # submit a numbered changelist
```

If submit fails, check `p4 opened` and `p4 resolve -n` for unresolved files.
