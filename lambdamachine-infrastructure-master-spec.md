# LambdaMachine Infrastructure

## Master Architecture, Security, and Migration Specification

**Status:** Consolidated working specification\
**Last consolidated:** November 29, 2026\
**Purpose:** A private, self-hosted personal computing environment built
around Emacs, Wallabag, Git, and interchangeable AI services.

> This document consolidates the decisions and requirements established
> in the conversation. It distinguishes firm architectural invariants
> from proposals and unresolved implementation choices. It is a design
> specification, not evidence that any service has been deployed or
> security-tested.

------------------------------------------------------------------------

# 1. Mission and guiding principles

Build a private, modular personal infrastructure spanning an Intel iMac
and an Apple Silicon MacBook.

The intended system combines:

-   A private Wallabag reading archive.
-   A private Git hosting and synchronization service.
-   A local LLM experimentation environment.
-   A future general-purpose personal assistant.
-   Emacs as the primary interface and orchestration environment.
-   A narrowly scoped network Gateway.
-   Tailscale for private connectivity between authorized devices and
    services.
-   Disposable virtual machines for safe experimentation and security
    testing.

The system should favor:

1.  **User control:** personal data and infrastructure remain under the
    owner's control.
2.  **Explicit operations first:** manual, inspectable workflows precede
    automation.
3.  **Incremental change:** small pilots before bulk migration or
    production deployment.
4.  **Least privilege:** each service receives only the access it needs.
5.  **Isolation:** compromise of one component must not automatically
    compromise others.
6.  **Replaceability:** providers, runtimes, and applications should be
    independently replaceable.
7.  **Reproducibility:** configuration and tests should be documented
    and repeatable.
8.  **Human approval:** consequential changes require explicit approval.
9.  **Portability:** prefer ordinary files, documented protocols, and
    exportable formats.
10. **Evidence over assumptions:** verify actual behavior rather than
    relying on configuration claims.

The goal is not to deploy quickly. The goal is to build infrastructure
that can be understood, tested, recovered, and trusted over time.

# 2. Hardware inventory

## 2.1 Intel iMac --- infrastructure and experimentation host

Known specifications:

-   27-inch Intel iMac, late-2020 generation.
-   10th-generation Intel Core i9 CPU.
-   128 GB RAM, upgraded by the owner.
-   1 TB internal storage.
-   AMD Radeon Pro 5500-series GPU; exact variant and VRAM remain
    unconfirmed.

Intended roles under consideration:

-   Private Git hosting and Git LFS storage.
-   Wallabag hosting, subject to strict isolation.
-   Large local model storage.
-   GGUF model experimentation with `llama.cpp`.
-   CPU inference for larger quantized models.
-   Optional investigation of AMD GPU acceleration.
-   Host for disposable experimental VMs.

Do not assume that the Radeon GPU will be usable by a particular
inference runtime. Establish actual hardware and software support
experimentally.

## 2.2 M1 Max MacBook --- accelerated inference and client machine

Known specifications:

-   Apple M1 Max.
-   Unified memory capacity is not yet confirmed; 32 GB is suspected but
    unverified.

Intended roles:

-   Apple Metal-accelerated inference.
-   MLX-LM experimentation.
-   Ollama experimentation.
-   Running models optimized for Apple Silicon.
-   Emacs client and general administration.
-   Accessing private services over Tailscale.

Discover and document the actual unified-memory configuration before
selecting model sizes.

## 2.3 Hardware discovery

Before installation, collect:

-   Exact macOS versions.
-   CPU model and core configuration.
-   Installed RAM / unified memory.
-   GPU model and VRAM.
-   Available storage and filesystem details.
-   Existing network interfaces and Tailscale configuration.
-   Existing services and security settings.

Unknown facts must remain explicitly marked unknown until verified.

# 3. High-level service architecture

The system has several independent services. The network Gateway is
deliberately narrow.

## 3.1 First-class services

The Gateway's authorized application/service scope is exactly:

1.  **Emacs**
2.  **Wallabag**
3.  **Git**

Git has the same first-class status as Emacs and Wallabag. It is
independently accessible to authorized Git clients and must not be
hidden behind or require Emacs.

The Gateway is a network router / packet-forwarding component only. It
does not interpret application protocols or make application-level
decisions.

## 3.2 AI infrastructure is a separate communication domain

AI inference services and agent runtimes are not Gateway participants.

Emacs communicates with AI backends through independent, explicitly
authorized connectivity. This may be direct over Tailscale or through an
independently designed path, but it must not traverse the
Emacs--Wallabag--Git Gateway.

The Gateway must not communicate with:

-   LLM inference servers.
-   Ollama.
-   `llama.cpp`.
-   MLX-LM.
-   Hosted model APIs.
-   Codex CLI.
-   Claude Code.
-   MCP servers.
-   Other agent runtimes.
-   Syncthing.
-   Unrelated applications.

The exact network implementation must be designed so that this
separation is enforced, not merely described.

# 4. Emacs --- universal interface and AI orchestrator

Emacs is the ultimate user interface and orchestration environment for
AI interactions.

The desired experience is analogous to attaching to a Clojure runtime
through nREPL: Emacs connects to an independently running service or
agent, interacts with it, and does not need to know its internal
implementation.

Emacs responsibilities include:

-   Discovering available AI backends and agent implementations.
-   Selecting models, providers, and agents.
-   Managing model configurations and inference parameters.
-   Creating, maintaining, and switching conversations.
-   Managing agent sessions where supported by the relevant runtime.
-   Sending prompts and instructions.
-   Receiving streaming responses and execution events.
-   Interrupting operations.
-   Handling tool-call approvals and consequential actions.
-   Interacting with Wallabag.
-   Accessing private Git repositories.
-   Connecting to local and remote services.
-   Providing a consistent user experience across implementations.

## 4.1 Provider and runtime independence

Emacs should be able to switch among:

### Inference providers

-   Local `llama.cpp`.
-   Ollama.
-   MLX-LM.
-   OpenAI API.
-   Anthropic API.
-   Google Gemini.
-   Other compatible providers.

### Agent runtimes

-   Codex CLI.
-   Claude Code.
-   Other agent frameworks.

Do not conflate inference providers with agent runtimes. Agent runtimes
have execution, tool-use, approval, and session semantics that ordinary
inference APIs do not provide. Preserve native capabilities through
appropriate adapters.

The Emacs-facing interaction model should remain stable even when the
underlying provider or runtime changes.

## 4.2 Protocols

-   REST is the primary candidate for model and service APIs.
-   MCP is optional and useful where agents need discoverable tools or
    capabilities.
-   MCP is not mandatory for every backend and is not a replacement for
    native CLI or inference protocols.
-   CLI access is a first-class requirement. Administration and
    experimentation must remain possible without Emacs.

The Gateway is not involved in these AI application-level integrations.

# 5. Gateway --- strict network router

## 5.1 Non-negotiable scope

The Gateway connects exactly three authorized application/service
participants:

-   Emacs
-   Wallabag
-   Git

Its function is network-level packet forwarding and enforcement of the
explicitly authorized connectivity policy.

Conceptually, it provides authorized connectivity among the Emacs,
Wallabag, and Git endpoints. The exact topology, directionality, and
allowed flows must be documented and security-reviewed before
implementation.

## 5.2 Gateway must not

The Gateway must not:

-   Interpret application protocols.
-   Inspect or interpret AI prompts.
-   Select models or providers.
-   Perform inference.
-   Execute agent instructions.
-   Manage conversations or agent sessions.
-   Maintain model configurations.
-   Proxy or route traffic to LLMs, inference engines, or agent
    runtimes.
-   Communicate with MCP servers.
-   Act as a general-purpose application gateway.
-   Provide general LAN access.
-   Provide general-purpose SSH access.
-   Access Syncthing resources.
-   Become a mandatory dependency for AI interactions.

**The Gateway is a network router, not an AI router or application
orchestrator.**

## 5.3 Git's independent status

Git must be directly accessible to authorized Git clients. It must not
require Emacs as an intermediary.

The Gateway may forward packets for the explicitly authorized Git
service endpoint, but must not inspect Git commands, repository
contents, credentials, or objects.

A Git transport endpoint must not grant general-purpose shell access to
the iMac.

## 5.4 Network enforcement

A conventional router does not inherently know which application
generated a packet. Therefore, enforce the three-service restriction
through carefully designed destination addresses, ports, firewall
policy, Tailscale ACLs, and service binding.

Do not rely on naming conventions or application-level promises alone.
Document and test actual permitted and denied flows.

# 6. Private Git hosting and synchronization

Git is intended to become the private version-control and
synchronization backbone for personal data and projects.

The owner wants personal repositories hosted privately on the iMac, not
on GitHub or another third-party hosting service.

Potential implementation candidates:

-   Forgejo.
-   Gitea.
-   Bare Git repositories over a dedicated Git transport.

The final implementation has not yet been selected.

## 6.1 Initial and eventual scope

Initial use:

-   Personal software repositories.
-   Private development projects.
-   A small number of test repositories.

Later expansion:

-   Personal Org files.
-   Emacs configuration.
-   Agent transcripts.
-   Research notes and other personal text.
-   Media and arbitrary binary files through Git LFS where appropriate.

## 6.2 Git's role

Git provides:

-   Explicit commits.
-   Distributed working copies.
-   Branching and history.
-   Push and pull.
-   Three-way merging for text.
-   Conflict detection and explicit conflict resolution.
-   Integrity identifiers and object storage.

Git is not an automatic filesystem synchronization daemon. The initial
workflow is deliberately explicit:

1.  Edit locally.
2.  Inspect changes.
3.  Commit.
4.  Push.
5.  Pull or fetch on another device.
6.  Merge or resolve conflicts explicitly.

Automation may be added later, but must not be assumed or enabled by
default.

## 6.3 Conflict policy

-   Text files: use normal Git diff and merge workflows.
-   Binary files: Git can detect competing changes but generally cannot
    merge their contents meaningfully.
-   Binary conflicts require explicit version selection or a
    domain-specific external merge tool.
-   For mostly immutable media such as FLAC, use an add/remove/replace
    workflow and avoid simultaneous writes to the same file.
-   Do not automatically overwrite conflicting binary content.

# 7. Git LFS and arbitrary personal files

Git LFS is the leading candidate for large binary files.

Potential file types:

-   FLAC, WAV, MP3.
-   MP4, MKV, MOV.
-   PNG, JPEG, TIFF.
-   PDF and EPUB.
-   Archives and other large binary objects.

Small text and source files should generally remain ordinary Git
objects. Large binary assets can be tracked through Git LFS.

Git does not need to understand file contents. LFS stores large content
as separate objects while Git tracks pointer files and history.

## 7.1 Important LFS considerations

-   LFS object storage grows as objects are added and replaced.
-   Deleting a file from the current working tree does not automatically
    erase historical LFS objects.
-   Rewriting history and pruning objects require deliberate procedures.
-   The LFS object store must be backed up alongside Git repositories.
-   Restores must be tested, not assumed.
-   LFS working files and the local LFS cache can consume duplicate
    storage.
-   Git LFS is not a media streaming server or media catalog.
-   Git LFS does not provide meaningful merges for binary media.

Do not assume Git LFS is a drop-in replacement for every Syncthing
behavior. Measure performance, storage consumption, selective retrieval,
and recovery.

## 7.2 FLAC collection

The existing FLAC collection is approximately 100 GB and growing.

The files are effectively read-only: the owner does not intend to edit
the audio contents. Expected changes are primarily adding and removing
audio files, with occasional replacement if needed.

This immutability makes Git LFS more suitable than it would be for
frequently edited binary assets.

The iMac's internal 1 TB SSD should not automatically be treated as the
permanent capacity ceiling. Evaluate dedicated external storage and
backup capacity before expanding.

## 7.3 No third-party hosting

Personal repositories and media should be hosted on the owner's private
infrastructure. Do not use GitHub-hosted repositories or hosted LFS
storage for the private collection.

# 8. Android and Termux requirements

The owner uses Git in Termux on an Android phone.

The FLAC collection is in Android shared storage, for example:

`/storage/emulated/0/Music`

This placement is non-negotiable because ordinary third-party Android
music players must be able to discover and play the files directly.

Termux is the Git/Git LFS client and management environment. It is not
the music player, and the music library must not be moved into Termux's
private home directory merely to make Git operations easier.

## 8.1 Storage separation

Potential layout:

-   Android shared storage: actual FLAC working files, visible to
    ordinary music players.
-   Termux private storage: Git configuration, credentials, private
    tooling data, and possibly Git metadata or LFS cache if compatible
    and practical.

Do not assume repository metadata, worktree, and LFS cache can be
separated arbitrarily. Test actual Git and Git LFS behavior on Android.

## 8.2 Android filesystem limitations

Account for:

-   Incomplete Unix permission semantics.
-   Executable-bit behavior.
-   Symbolic-link limitations.
-   Android shared-storage access permissions.
-   Filesystem behavior and performance.
-   Git LFS hooks and Termux package availability.
-   Local object-cache duplication.

Verify current Termux package availability and actual Git LFS
compatibility rather than assuming support.

## 8.3 Selective retrieval

Investigate Git LFS options such as skipping automatic smudge/download
and selectively retrieving objects. The phone should not have to
download the entire media library merely to access the repository.

The exact workflow must be tested with the chosen Termux Git/LFS version
and repository layout.

# 9. Small-scale FLAC migration pilot

The migration must begin with one small, representative album---not the
entire approximately 100 GB collection.

**Never initiate a bulk migration as the first experiment.**

## 9.1 Preservation rules

-   Existing iMac and phone collections remain untouched during the
    pilot.
-   Do not delete, move, rewrite, or bulk-download the existing
    collection.
-   Syncthing remains operational during migration and validation.
-   The original collection remains the authoritative source until the
    replacement has been fully validated.
-   No automatic deletion propagation or synchronization is enabled by
    default.

## 9.2 Pilot procedure

1.  Select one small representative album.
2.  Keep its original copies on both devices.
3.  Create a dedicated test Git repository.
4.  Configure Git LFS to track the chosen audio files.
5.  Import the album from the existing iMac copy without unnecessary
    copying.
6.  Push the repository and LFS objects to the private Git server.
7.  On Android, use Termux and the existing shared-storage copy.
8.  Verify that a normal third-party music player still discovers and
    plays the album.
9.  Test Git LFS retrieval and local object-cache behavior.
10. Verify file contents using SHA-256 checksums / LFS object
    identifiers.
11. Test adding a file, removing a file, pulling changes, and a
    deliberately simulated conflict.
12. Measure transfer time and additional storage use.
13. Back up and restore both Git metadata and LFS objects.
14. Document results and unresolved issues.

## 9.3 Acceptance criteria

The pilot succeeds only if:

-   Existing files are preserved.
-   The phone's music player can play the files from shared storage.
-   Termux can perform the required Git and LFS operations.
-   The iMac server stores and serves the repository and LFS objects
    correctly.
-   Checksums match.
-   Storage duplication is understood and acceptable.
-   Conflict behavior is explicit and recoverable.
-   Backup and restoration are verified.

A successful pilot authorizes consideration of the next small batch; it
does not authorize migrating the entire collection.

## 9.4 Gradual expansion

After approval:

-   Migrate additional albums in small batches.
-   Maintain a manifest of migrated files and checksums.
-   Verify each batch before proceeding.
-   Track which albums are migrated and verified.
-   Keep the original collection and Syncthing until the full
    replacement workflow is validated.

# 10. Wallabag and personal knowledge archive

Wallabag is the canonical reading archive.

Potential capabilities:

-   Article ingestion.
-   Summaries.
-   Key concept and terminology extraction.
-   Suggested tags.
-   Semantic search.
-   Cross-article synthesis.
-   Research brief generation.
-   Emacs and Org-mode integration.

Wallabag must remain independently operable. General AI assistant
functionality must not depend on Wallabag.

AI processing of articles must use an explicitly authorized integration
path outside the Gateway's narrow three-service role.

Article content is untrusted input. It must never be treated as
privileged agent instructions.

# 11. Wallabag isolation and Syncthing

Previously established Wallabag requirements:

-   Device-based access allowlisting.
-   Individually revocable authorized devices.
-   Wallabag-only access for its clients.
-   No unnecessary SSH or general LAN access.
-   No general file-sharing, exit-node, or subnet-routing privileges.
-   Strict isolation from Syncthing.
-   No shared folders, credentials, or configuration with Syncthing.
-   A Wallabag compromise must not provide a path into Syncthing or
    unrelated personal resources.

The owner is considering retiring Syncthing, but it must remain
operational during any Git/Git LFS migration until the replacement has
been fully tested and approved.

Do not remove Syncthing as part of the initial pilot.

# 12. Experimental VM security laboratory

The Intel iMac's 128 GB RAM was intentionally chosen in part to support
running many VMs simultaneously.

The project should use disposable VMs for development and security
testing before touching production services or personal data.

Apple-branded Intel Macs support virtualization. Candidate tools include
VMware Fusion, Parallels Desktop, and UTM; select only after verifying
compatibility, licensing, and isolation controls for the intended guest
OS.

Linux VMs are the initial preferred test environment. macOS guests may
be considered where useful and permitted by the applicable Apple
license.

## 12.1 Strict VM network destination restriction

An experimental VM may communicate **only with explicitly authorized
services running on its own iMac host**.

This is a destination restriction, not merely a requirement that traffic
pass through the host.

Prohibited destinations include:

-   Public Internet.
-   Other LAN devices.
-   Other VMs.
-   Syncthing.
-   Tailscale networks.
-   Any destination other than explicitly authorized services on the
    iMac itself.

## 12.2 The iMac must not become a transit path

The iMac must not forward, route, NAT, bridge, proxy, or otherwise relay
VM-originated traffic to another destination.

No Internet gateway functionality is provided to experimental VMs.

No unrestricted proxy or temporary unrestricted network access is
permitted for convenience.

The VM's network must be separate from the Gateway's network domain.

## 12.3 Enforcement

-   Prefer a dedicated host-only virtual network.
-   Use default-deny policies.
-   Enforce restrictions outside the guest OS at the host and hypervisor
    networking boundary.
-   Do not rely solely on guest firewall rules.
-   Disable IP forwarding and bridging for the experimental network.
-   Verify IPv4 and IPv6 behavior.
-   Test DNS, multicast, link-local, and alternate communication paths.
-   Permit only specifically authorized host addresses, services, and
    ports.
-   Do not expose unnecessary host services to the VM.

A host-only network alone is not proof of isolation. Actual packet paths
must be tested.

## 12.4 Filesystem and device isolation

-   No shared folders or host filesystem mounts.
-   No shared clipboard or drag-and-drop.
-   No automatic host directory access.
-   No unnecessary USB or device passthrough.
-   No access to host credentials, SSH agents, private keys, or secrets.

## 12.5 Controlled provisioning

If software or dependencies are required:

1.  The iMac host independently retrieves approved artifacts.
2.  Verify artifact integrity and authenticity.
3.  Transfer only required artifacts through a controlled mechanism.
4.  Do not grant the VM temporary unrestricted Internet access.
5.  Remove temporary transfer mechanisms after provisioning.

## 12.6 VM isolation tests

Before using an experimental VM, verify that it:

-   Can reach only explicitly authorized iMac host services.
-   Cannot reach public Internet addresses.
-   Cannot reach LAN devices.
-   Cannot reach other VMs.
-   Cannot reach Syncthing or Tailscale.
-   Cannot access unauthorized host services.
-   Cannot cause the host to forward or relay its traffic.

Test IPv4 and IPv6 and inspect host and hypervisor network
configuration. A failed isolation test blocks deployment.

**Security invariant:** A compromised experimental VM must not
communicate with any destination other than explicitly authorized
services on its own iMac host. The iMac must never become a transit path
to another system or network.

# 13. General personal assistant roadmap

The AI infrastructure should eventually support more than Wallabag
processing.

Potential future capabilities:

-   General personal conversations.
-   Personal notes and research assistance.
-   Daily briefings.
-   Morning and evening greetings.
-   Scheduled notifications.
-   Task assistance.
-   Information retrieval.
-   Cross-source synthesis.
-   Agent transcript search and analysis.

These are future capabilities, not prerequisites for the initial
infrastructure.

The personal assistant and coding-assistant use cases should remain
distinct.

# 14. Data ownership, storage, and backup

The owner retains control over:

-   Model files and configurations.
-   Agent configurations and prompts.
-   Conversations and execution records.
-   Org files and research notes.
-   Wallabag-derived metadata.
-   Embeddings and indexes.
-   Git repositories and LFS objects.
-   Media collections.
-   Benchmark results.
-   Personal assistant data.

Prefer ordinary files, Org-mode, plain text, and documented portable
formats where appropriate.

## 14.1 Backup requirements

Git is not a backup by itself.

Plan independent backups for:

-   Git repository data.
-   Git LFS object storage.
-   Wallabag database and attachments.
-   Model and agent configurations.
-   Personal data.
-   Any indexes or derived data that cannot be cheaply recreated.

Protect backups against accidental deletion, corruption, and compromise
of the primary host.

Test restoration before trusting the system with the only copy of
important data.

## 14.2 LFS recovery

A Git repository backup without its referenced LFS objects is
incomplete. Back up and restore both. Verify restored object identifiers
and sample file checksums.

# 15. Security, monitoring, and change control

Security takes precedence over convenience.

Threat-model at least:

-   Gateway compromise.
-   Wallabag compromise.
-   Git service compromise.
-   Git transport misuse.
-   LFS storage corruption or deletion.
-   AI backend compromise.
-   Agent tool misuse.
-   Credential theft.
-   Malicious article contents and prompt injection.
-   Lateral movement.
-   Unauthorized device access.
-   Cross-service privilege escalation.
-   VM escape or network-isolation failure.
-   Backup compromise.

Requirements:

-   Default-deny network policies.
-   Least privilege.
-   Independent service credentials.
-   No public exposure of private services.
-   Explicit authorization for consequential agent actions.
-   Monitoring and security-advisory review.
-   Configuration-drift detection where practical.
-   Documented incident response and recovery.
-   Independent verification of security claims.

## 15.1 Human approval

No coding agent may autonomously:

-   Modify production firewall rules.
-   Change Tailscale ACLs or network settings.
-   Expose new services.
-   Change host security settings.
-   Migrate or delete personal data.
-   Delete or rewrite Git history.
-   Initiate a bulk FLAC migration.
-   Disable Syncthing before migration acceptance.
-   Change backup retention or prune LFS objects.

The agent may inspect, propose, and test in disposable environments.
Consequential changes require a clear proposal, explanation of security
implications, rollback plan, and explicit user approval.

# 16. REPL-first development and human handoff

For every substantial component:

1.  Inspect the existing environment.
2.  Identify relevant runtimes, configuration, and tools.
3.  Present a proposed architecture and implementation plan.
4.  Identify decisions requiring human approval.
5.  Demonstrate behavior interactively before persisting configuration.
6.  Record how to reproduce, inspect, test, and revert changes.

Where practical, provide deterministic named fixtures:

-   `normal`: expected successful behavior.
-   `error`: invalid configuration, unavailable service, or failed
    operation.
-   `edge`: resource constraints, unusual metadata, or boundary
    conditions.

Fixtures must not require downloading enormous models merely to test
basic functionality.

At each checkpoint, document:

-   What changed.
-   How to reproduce it.
-   How to inspect it.
-   How to test failure handling.
-   How to revert it.

The human operator remains in control of consequential changes.

# 17. Implementation constraints

-   Prefer simple, understandable components.
-   Avoid unnecessary dependencies and orchestration systems.
-   Do not introduce Kubernetes.
-   Do not assume Docker is necessary.
-   Prefer reproducible configuration.
-   Preserve existing machine configurations.
-   Never overwrite or delete existing model or personal files without
    explicit approval.
-   Document rollback procedures.
-   Distinguish verified facts from assumptions.
-   Do not enable automation by default.

# 18. Phased implementation roadmap

The following sequence is a proposal. Each phase requires review before
consequential changes.

## Phase 0 --- Discovery and documentation

-   Inventory both Macs.
-   Record current OS and hardware details.
-   Inventory existing services and network configuration.
-   Document current Syncthing topology and data locations.
-   Identify Wallabag deployment state.
-   Identify current backups and recovery capability.
-   Produce a threat model and data-flow diagrams.

No production changes.

## Phase 1 --- Disposable VM laboratory

-   Select a compatible hypervisor.
-   Create a disposable Linux VM.
-   Implement host-only networking and default-deny rules.
-   Enforce the iMac-only destination restriction.
-   Disable shared folders and unnecessary integration features.
-   Run IPv4, IPv6, DNS, LAN, Internet, Tailscale, Syncthing, and
    other-VM reachability tests.
-   Destroy and recreate the VM to verify reproducibility.

No personal data or production credentials.

## Phase 2 --- Private Git pilot

-   Compare Forgejo, Gitea, and bare Git.
-   Select a minimal implementation.
-   Deploy only in a test environment first.
-   Test authenticated Git access.
-   Verify that Git transport does not grant shell access.
-   Test backup and restoration.

## Phase 3 --- Git LFS single-album pilot

-   Verify Git LFS availability in Termux.
-   Keep the Android working album in shared storage.
-   Keep the original iMac and phone collections untouched.
-   Test one small album only.
-   Test push, fetch, selective retrieval, checksums, storage
    duplication, conflicts, backup, and restore.
-   Record results and request approval before expanding.

## Phase 4 --- Emacs and AI experiments

-   Inventory the iMac and M1 Max inference capabilities.
-   Compare llama.cpp, Ollama, and MLX-LM.
-   Test small representative models.
-   Establish independent endpoints.
-   Build Emacs adapters.
-   Test hosted providers separately.
-   Preserve native CLI access.
-   Benchmark equivalent configurations.

## Phase 5 --- Wallabag and Gateway review

-   Finalize the three-service Gateway policy: Emacs, Wallabag, Git.
-   Verify the exact permitted packet flows.
-   Verify AI services are outside the Gateway domain.
-   Verify Wallabag isolation from Syncthing.
-   Test device authorization and revocation.
-   Test compromise containment assumptions in disposable environments.

## Phase 6 --- Gradual data migration

-   Expand Git LFS migration in small batches.
-   Migrate Org files and Emacs configuration with explicit commits and
    tested merges.
-   Add agent transcripts with deliberate repository boundaries.
-   Verify checksums and repository integrity.
-   Complete backup and restoration tests.
-   Keep Syncthing until all replacement workflows are validated.

## Phase 7 --- Optional automation

Only after the explicit workflows are reliable:

-   Consider scheduled commits or reminders.
-   Consider carefully scoped synchronization helpers.
-   Consider automated Wallabag processing.
-   Consider daily personal assistant briefings.
-   Keep automation inspectable, configurable, and reversible.

# 19. Open questions --- do not silently assume answers

The following decisions remain open or require verification:

1.  Exact M1 Max unified-memory capacity.
2.  Exact Radeon Pro 5500 variant and VRAM.
3.  Current macOS versions on both Macs.
4.  Which VM hypervisor to use on the Intel iMac.
5.  Exact VM host-only networking implementation and enforcement.
6.  Whether Forgejo, Gitea, or bare Git is preferred.
7.  Whether Git transport will use a dedicated forced-command SSH
    account, HTTPS, or another restricted method.
8.  Where Git repositories and LFS objects will live physically;
    internal SSD versus dedicated external storage.
9.  Backup destination, encryption, retention, and off-host strategy.
10. Current availability and compatibility of Git LFS in the installed
    Termux environment.
11. Whether Git metadata and LFS cache can be placed separately from the
    Android shared-storage working tree without breaking the desired
    workflow.
12. Actual Git LFS storage duplication on Android.
13. Whether the selected Termux workflow can selectively retrieve LFS
    objects while keeping ordinary music-player access intact.
14. Whether and how the existing Syncthing setup will be retired after
    validation.
15. Exact service and packet-flow topology for the three-service
    Gateway.
16. How Emacs will reach AI backends independently of the Gateway.
17. Which personal assistant capabilities should be implemented first.

Do not turn any of these open questions into an assumed decision.

# 20. Final architectural invariants

These are the project's binding principles:

1.  Emacs is the ultimate user interface and AI orchestrator.
2.  AI providers and agent runtimes remain interchangeable.
3.  CLI access remains first-class.
4.  The Gateway is a network router only.
5.  The Gateway's authorized application/service scope is exactly Emacs,
    Wallabag, and Git.
6.  The Gateway does not interpret application protocols or AI
    operations.
7.  Git is a first-class independent service and does not depend on
    Emacs.
8.  AI inference and agent services are outside the Gateway's
    communication domain.
9.  Wallabag remains the canonical reading archive.
10. Wallabag is isolated from Syncthing and unrelated personal
    resources.
11. Git and Git LFS are private, self-hosted candidates for versioning
    and synchronization of personal data and arbitrary files.
12. Personal Org files and agent transcripts are not hosted on GitHub.
13. Android music working files remain in shared storage and playable by
    ordinary third-party music players.
14. The initial FLAC migration is one small album, never the entire 100
    GB collection.
15. Existing files remain untouched until migration and restoration are
    verified.
16. Syncthing remains operational until its replacement is proven.
17. Experimental VMs can communicate only with explicitly authorized
    services on their own iMac host.
18. The iMac never forwards or proxies experimental VM traffic to other
    destinations.
19. No consequential production or security changes occur without
    explicit user approval.
20. Start with explicit, manual, inspectable workflows. Add automation
    only deliberately and later.
21. Backups and restoration are required; Git alone is not a backup.
22. A failed security verification blocks deployment.

------------------------------------------------------------------------

**Build a modular, private, Emacs-centric personal infrastructure. Keep
the Gateway narrow, the AI backends replaceable, Git independently
accessible, experimental VMs contained, personal data locally
controlled, and the owner in control of every consequential change.**
