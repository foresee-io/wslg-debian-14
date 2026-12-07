# Independent review process

## 1. Roles

| Role | Rights | Duties |
|---|---|---|
| **Integrator** (the agent doing the work) | maintains the patch series | decides what is true; re-derives every finding; fixes, rejects or accepts each with evidence; keeps docs in sync |
| **Interop reviewer** | **read-only** | compares port semantics against the corresponding WSLg source revision contract by contract; adversarial, must try to construct a failure |
| **Penetration auditor** | **read-only** | walks the *graph*: producer→consumer of every env var, fd, socket, shared-memory object, launch ordering; hunts for contracts that are read-but-ignored or produced-but-unconsumed |

Rules: a reviewer never edits files, never runs the build, never "fixes on the
way". If a reviewer needs a build to judge, the integrator builds it first and
the reviewer inspects the artifact.

---

## 2. Reviewing a change

1. **Freeze a target.** State exactly what is under review: the patch revision
   and the digest of the image or VHD under review. A review of "the tree"
   without an artifact identity is not reviewable later.
2. **Brief the reviewer with the delta**, not with your conclusions. Give file
   paths and the upstream counterpart, never "this is correct because".
3. **Reviewer returns numbered findings**: `F<n> [SEVERITY] evidence (file:line,
   both sides) → impact → suggested fix`, then `VERIFIED EQUIVALENT` (what was
   positively checked), then a verdict.
4. **Integrator triage** (see §3) — this is the actual work.
5. **Fix + regenerate**: export the patch before regenerating `work/`, then build
   and verify the resulting artifact. A fix that is not reproducible from `patches/` did not happen.
6. **Re-review the delta**, and *also* ask for a regression pass on previously
   verified items (including the behaviors affected by the change).
7. **Log the round** in the working review notes with its artifact identity, findings, verdict, what was
   fixed, what was rejected and why.

Acceptance = **zero open findings, re-verified by the integrator, on the shipped
artifact, across two independent lenses.** Not "the reviewer stopped
complaining".

---

## 3. Finding triage

| Question | If yes | If no |
|---|---|---|
| Can I reproduce the claim in the code/binary myself? | proceed | **reject with evidence**; note it in the round log |
| Is the divergence *introduced by this port*? | usually fix | mark `upstream-inherited`, fix only if it changes behaviour we care about (document the acceptance) |
| Does it change observable interop behaviour (window appears, input, audio, clipboard, launch)? | fix this round | INFO/backlog with a reason |
| Can the audit be extended to catch it forever? | add the check **with the fix** | explain why it is untestable in-container |
| Does the fix itself need a re-review? | yes, always | — |

Severity is a *property of the failure mode*, not of the reviewer's confidence:
CRITICAL = interop dead/security; MAJOR = wrong behaviour in a normal path;
MINOR = degraded edge behaviour; INFO = diagnostics/docs.

## 4. Recording decisions

Record each finding with its severity, the affected behavior, the patch or
artifact examined, the evidence and the disposition. Keep individual run
records in the reviewer's working notes. Record which claims could be
reproduced and which require a Windows host to resolve.

Compare each proposed fix with the upstream behavior and exercise the
observable result. For example, a window creation message identifies a
protocol event. To check presentation, inspect the pixels and the window
that receives them. If the artifact changes, repeat the affected checks
against its new identity.
