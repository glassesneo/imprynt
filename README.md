# imprynt

Managed materialization of Nix-built files outside the Nix store.

**Experimental.** The Zig engine installs, updates, and removes regular files
with journaled recovery. A CLI and Nix generation/application helpers are
available; their interfaces are not yet stable. First-party framework modules
are not implemented.

The first use case is real-file font installation on macOS. Planned first-party
integrations are Home Manager, nix-darwin, and NixOS; other integrations will
use the same generation and application building blocks. The engine takes
explicit destinations and runs with the caller's privileges.

## Behavior

- Own individual files, leaving unrelated manual files alone.
- Reject conflicts before changing managed destinations.
- Recover interrupted applications by rolling back before commit or finishing
  cleanup after commit.
- Stop recovery rather than silently overwrite unexpected external changes.
- Materialize source symlinks as regular files.

See [deployment behavior and safety limits](docs/deployment.md) before applying
files. The tests do not establish production safety.

## Nix integration

Add the flake input, following the consumer's Nixpkgs:

```nix
inputs.imprynt = {
  url = "github:glassesneo/imprynt";
  inputs.nixpkgs.follows = "nixpkgs";
};
```

With `imprynt` from your flake outputs' inputs, create a deployment using the
consumer's `pkgs`:

```nix
imprynt.lib.mkDeployment {
  inherit pkgs;
  name = "example";
  root = "/absolute/destination";
  stateDirectory = "/absolute/private/state";
  trees = [{
    source = "${somePackage}/share/data";
    prefix = "example";
    # Optional: include only these file extensions, ignoring case.
    extensions = [".ttf" ".otf"];
  }];
}
```

Run the resulting package's `bin/apply` from the consumer's activation lifecycle.
It creates the destination root and private state directory, then applies its
manifest. Keep this step registered with an empty declaration when removing
its last file, so removal is reconciled. Do not share one state directory
between unrelated deployments.

To manage a changing set of deployments, use `lib.mkDeployments`:

```nix
imprynt.lib.mkDeployments {
  inherit pkgs;
  stateDirectory = "/absolute/private/states";
  deployments.fonts = {
    root = "/absolute/destination";
    trees = [ ... ];
  };
}
```

Each deployment keeps its state in a subdirectory named after it. Its
`bin/apply` first retires every state there whose name is no longer declared,
removing the files it manages, then applies the declared deployments. Removing
or renaming an entry is therefore enough to clean up after it. The state
directory belongs to the set: a subdirectory that is not imprynt state stops the
application.

`lib.mkManifest { pkgs; files = [...]; trees = [...]; }` exposes generation
separately. Trees are enumerated during a build, without import-from-derivation.
Each tree preserves relative paths beneath its optional prefix. Explicit files
have `path`, `source`, and optional numeric `mode` (default 420, or POSIX 0644).
The deployment package exposes `manifest`, `root`, and `stateDirectory`.
`lib.types.entry` and `lib.types.tree` provide matching Nix option types for
consumer-owned modules.

## CLI

```sh
nix run github:glassesneo/imprynt -- --help
imprynt apply --root /absolute/destination --state /absolute/private/state --manifest files.json
imprynt recover --root /absolute/destination --state /absolute/private/state
imprynt retire --state /absolute/private/state
```

Direct CLI use requires existing root and state directories. A manifest is
`{"version":1,"files":[{"path":"relative/file","source":"/absolute/source"}]}`.
`recover` resolves an unfinished transaction without applying a new declaration;
it does not remove an otherwise committed deployment. `retire` removes every
file a state manages, at the root it recorded, and then the state itself.

## Development

```sh
nix develop
zig build test
treefmt --fail-on-change
```

The lock file pins `silversquirl/zig-flake`; the shell provides Zig 0.17.1,
ZLS 0.17.0, `lldb`, and `treefmt` (Nix + Zig). Zig is a build dependency, not a
runtime dependency.

Run the formatting, engine, and integration checks with:

```sh
nix fmt
nix build \
  .#checks.aarch64-darwin.formatting \
  .#checks.aarch64-darwin.engine \
  .#checks.aarch64-darwin.integration
```

Use the corresponding check attribute on Linux. Tests use isolated temporary
directories under `.zig-cache/tmp`, not the user's home or font directories.
To cross-compile tests without executing them:

```sh
zig build check -Dtarget=aarch64-linux
zig build check -Dtarget=x86_64-linux
```

The flake exposes aarch64-darwin, aarch64-linux, and x86_64-linux outputs.
CI runs the native engine and integration checks on each platform. Font discovery
and framework activation are separate from these checks. See the
[deployment safety limits](docs/deployment.md#safety-limits-and-remaining-work)
for behavior they do not establish.

## License

[MIT](LICENSE).
