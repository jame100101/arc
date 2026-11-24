# ARC: shared campaign profile ownership
Developer-only bug reproduction and future acceptance contract. **Not a production lock or a passing-game smoke test.** Nothing here is imported by the game, exported in a package, or registered with CI.

## Linux reproduction
Use a clean ARC source tree with all assets available at the affected commit (verified source `86ab424c8e52a84506b5497020d13a33747c6fb8`) or this documentation commit, and the official Godot 4.6.3 Linux editor. On Linux with Bash and standard GNU utilities, from source root:

```sh
bash docs/profile-ownership-qa/run-linux.sh . /absolute/path/to/Godot_v4.6.3-stable_linux.x86_64
```

The script stages its own copy of the game in a fresh directory printed on launch. All processes use a new private HOME/XDG; only the two processes within a case share that case's clean profile. No real player profiles, current project cache or platform launcher are used. Keep the printed directory for inspection. Only an owned child is terminated in the ended control. The script exits zero and prints `REPRODUCED` **when it detects the bug and passes the negative control**. A nonzero exit means the reproduction did not complete as expected: inspect the import and per-case logs; it is not, by itself, evidence of a repair.

- **Overlap:** A starts M1 from the real menu; B opens the real menu while A is still alive and writes an unpaid abandon for A's generation-one active sortie. A then walks the actual pickup/console/extraction route with synthetic input; the world finishes, but A's settlement and visible Retry Save both report `ERR_BUSY`. A 25 and B 2 assertions detect this bug. The main profile bytes do not change again when A fails to settle.
- **Ended control:** Terminate and reap the owned A at the same initial checkpoint. B now correctly converts the abandoned attempt to an unpaid receipt, two checks. The checkpoint and post-recovery JSON are byte-identical to the overlap case, so save contents alone cannot distinguish ownership.
- Linux only; no real input devices, rendered pixels or packaged launch verified by this reproduction.

## Repair acceptance
Acquire an exclusive OS-held lock on a persistent sibling lockfile for the canonical profile directory **before** the first `ArcCampaign.open_profile()` service call. That call may migrate or recover the file before the player starts a new sortie. Keep the lock across scene changes, through every campaign write, and let the OS release it on abnormal process exit. Never remove or truncate the lockfile to resolve contention, and do not lock the JSON that gets atomically renamed. Direct unarmed test maps should remain isolated. Leave the stale-generation guard independent. Reject occupied or unsupported ownership without attempting campaign recovery; test a safe retry, normal close, a crash before confirmation, and a crash after confirmation that must grant exactly one reward.

A separate isolated Linux proof used a nonblocking kernel lock held across a QA launcher replacing itself with Godot. It blocked a symlink alias, left main and backup bytes untouched under contention, let the original M1 finish, and proved automatic release after forced exit. A separate service-level confirmed checkpoint (not a physical sortie) then recovered one reward. It is not an in-process implementation or a shipped dependency. Production must test the packaged entry on Linux x64, Windows x64, and both macOS Universal slices, including access errors, same-profile aliases and two unrelated profiles. Use separately reviewed support for remote filesystems; advisory locks cannot constrain older non-cooperating binaries.

References: [Linux flock](https://man7.org/linux/man-pages/man2/flock.2.html), [Apple flock](https://developer.apple.com/library/archive/documentation/System/Conceptual/ManPages_iPhoneOS/man2/flock.2.html), [Windows LockFileEx](https://learn.microsoft.com/en-us/windows/win32/api/fileapi/nf-fileapi-lockfileex), [Godot 4.6 extension export](https://docs.godotengine.org/en/4.6/tutorials/scripting/gdextension/gdextension_file.html).
