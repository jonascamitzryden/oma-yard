## Summary

Describe the user-visible change and why it is needed.

## Validation

- [ ] `omarchy plugin validate .`
- [ ] `qmllint -I "$OMARCHY_PATH/shell" ./*.qml`
- [ ] `bash -n bin/yard bin/yard-ensure bin/lib/*.sh`
- [ ] JSON validation and `git diff --check`

## Safety and documentation

- [ ] No secrets, private paths, generated state, or symlinks are included.
- [ ] Documentation covers new dependencies, downloads, services, privileges,
      process ownership, and cleanup behavior where applicable.
- [ ] Security-sensitive changes do not expose credentials or unsafe commands.
