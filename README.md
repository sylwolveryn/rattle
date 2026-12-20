# Hello, Rattle

A "hello world" command-line app in [Rattle](https://github.com/anthropics/rattle), with nine short lessons, plus a cheat sheet and a comparison with other languages.

## What Rattle is

Rattle is a Rust-like systems language from Anthropic, published on 17 December 2026 as a research preview. Functions can carry **contracts**, and the compiler refuses to build the program until it has a machine-checked **proof** that the code meets them, down to the bytes of the executable.

Its authors' reasoning is that when AI writes most code, people should only have to review *what* a program promises, and a checker should verify the rest.

It's an experiment, not a tool for real projects yet: it is unmaintained, has known bugs, isn't security audited, and only targets x86-64 Linux. It has no package manager and no GUI library, which is why this is a command-line app.

## Run it

The compiled program isn't in the repository. After a fresh clone, first run these two from PowerShell in this folder. They need WSL with Ubuntu and about 5 GB of disk, and took about 45 minutes on a 4-core PC:

```powershell
wsl -d Ubuntu -- bash scripts/1-setup-toolchain.sh
```

```powershell
wsl -d Ubuntu -- bash scripts/2-build.sh
```

Then start it:

```powershell
wsl -d Ubuntu -- ./build/hello
```

Type a name, then a lesson's number, `a` for all of them, or `q` to quit.

| File                                                         |                                                                          |
| ------------------------------------------------------------ | ------------------------------------------------------------------------ |
| [smoke/main.rt](smoke/main.rt)                               | The shortest hello world                                                 |
| [src/main.rt](src/main.rt), [src/lessons.rt](src/lessons.rt) | The app and its lessons, in Rattle's Rust dialect                        |
| [src/proved.rt](src/proved.rt)                               | **Start here for what's new**: contracts, an invariant and a linear type |
| [mini_std/](mini_std/lib.rt)                                 | A tiny stand-in for the standard library                                 |
| [scripts/](scripts/2-build.sh)                               | Setup and build                                                          |

To rebuild after an edit, which takes about two minutes:

```powershell
wsl -d Ubuntu -- bash scripts/2-build.sh
```

### What this build doesn't do

**No contract in this app has been checked.** Rattle has no download, and building its full compiler needs 32 GB of memory and 4 to 6 hours on 12 cores. So this uses the small bootstrap compiler from the same repository. It produces a real executable, but it:

- ignores contracts, and doesn't run the borrow checker or insist that linear values are used, so it accepts some wrong programs
- is slow, so its build times say nothing about Rattle's real speed
- can't fit the real standard library in this PC's memory, so there is no `String`, `Vec` or `println!` here

The contracts follow the official guide, but expect to adjust them, and to write some proofs, with the full compiler.

The toolchain is in `~/rattle-lab` inside WSL. To remove it, run `wsl -d Ubuntu -- bash -c 'rm -rf ~/rattle-lab'`.

## Cheat sheet

### Same as Rust

```rattle
let mut n = 41;                          // immutable unless mut
fn grow(n: &mut u64) { *n += 1; }        // one writer, or many readers
struct Point { x: i32, y: i32 }
enum Shape { Circle(u32), Square { side: u32 } }
match shape { Shape::Circle(r) => r, Shape::Square { side } => side }
trait Area { fn area(&self) -> u64; }    // generics, dyn, closures, async too
let value = parse(text)?;                // return early on Err
println!("Hello, {name}!");              // in the full std
```

### New in Rattle

| Write | Meaning |
|---|---|
| `requires { P }` | Each caller has to prove `P`. Nothing checks it at run time. |
| `ensures { Q }` | `Q` holds if the function returns |
| `result`, `x.now`, `x.old`, `x.new` | In a clause: the returned value, what a `&` points to, and a `&mut` before and after |
| `≡` `×` `⊎` `→` | Equals, and, or, implies. The text in the braces is AnTT, the proof language. |
| `prove! { P };` | A fact to prove partway through a body |
| `ghost name: { P },` | An invariant, as a struct field that exists only in proofs |
| `#[never_panics]`, `#[total]` | Proved never to panic; proved to also always end |
| `#[unconfined]` | May do any IO, such as `println!` |
| `#[derive(Drop)]` | The value may go out of scope. **Without it, a type is linear and must be used up.** |
| `#![dialect(Rust)]` | Ordinary Rust rules: run-time checks, no contracts needed. `.rs` files get this automatically. |

### Operators ask for a proof

| Write | Prove | Or avoid it with |
|---|---|---|
| `a + b`, `a - b`, `a * b` | It doesn't overflow | `wrapping_add`, `checked_add`, `saturating_add` |
| `a / b` | `b` isn't zero | Testing `b != 0` first, which the proof can use |
| `a[i]` | `i` is in bounds | `a.get(i)` |
| `n as u8` | The number fits | `u8::try_from(n)` |

### Project layout and commands (full toolchain)

| | |
|---|---|
| `src/*.rt` | Code and contracts |
| `specs/*.antt` | The definitions that contracts use |
| `proofs/*.antt` | The proofs, which reviewers needn't read |
| `BUILD.bazel` | `rattle_binary(name = "hello", deps = ["@rattle//library/std"])` |
| `bazel build //:hello` | Builds, and fails unless every proof checks |
| `bazel run //:hello.dev` | Rechecks only what changed |
| `rattle build --unproved` | Fast build with **no guarantees**, even for safe code |

## Rattle and Rust

| | Rust | Rattle |
|---|---|---|
| Memory safety | Types and borrow checker; `unsafe` is on your honor | The same, and `unsafe` blocks have to be proved too |
| Correct results | Tests | Contracts with proofs, if you write them |
| Overflow | Panics in debug, wraps in release | Must be proved impossible |
| Bad index | Panics | Must be proved impossible |
| Unused value | Dropped silently | Compile error, unless its type has `Drop` |
| Panic | Unwinds by default | Always ends the process |
| Generics | One copy per type | Can share one copy, so there is less to compile |
| Backend | LLVM | Its own, proved correct |
| Packages | Cargo, crates.io | None; Bazel in a monorepo |
| Platforms | Almost everything | x86-64 Linux |

### Is it 10x faster to build?

The README states 10x faster debug builds, and under 100 ms from an edit to a binary, as **goals**. I found no measurements from Anthropic. [An independent benchmark](https://github.com/iiviie/rattle-vs-rust) supports them for builds that skip proofs:

| 22,014 generated lines | Rust | Rattle, no proofs |
|---|--:|--:|
| Clean debug build | 4,790 ms | 201 ms |
| Rebuild after a small edit | 1,010 ms | 206 ms, or 36 ms with the compiler kept running |
| Clean optimized build | 8,705 ms | 2,871 ms |

Three things to keep in mind:

- **Those fast builds have no safety guarantee.** With proofs on, two small functions took about 4 seconds to check in the same benchmark, against 0.08 s to rebuild them in Rust.
- Skipping the run-time checks made programs only about 1% faster there. The point of the proofs is correctness.
- It's one benchmark on generated code and shared machines, itself written with Claude.

Likely reasons for the speed are in its design: its own code generator in place of LLVM for debug builds, generic functions that needn't be copied for each type, and no debug info. The benchmark's 24x is closer to 20x against Rust without debug info.

## Rattle and other languages

| | Rattle | C | C# | Java | Node.js |
|---|---|---|---|---|---|
| Runs as | Native code | Native code | JIT, or native AOT | JIT on the JVM | JIT in V8 |
| Memory | Ownership | By hand | Garbage collector | Garbage collector | Garbage collector |
| Bad index | Won't compile unproved | Undefined behavior | Exception | Exception | `undefined` |
| Integer overflow | Won't compile unproved | Undefined if signed | Wraps by default | Wraps | Numbers are floats |
| Null | `Option` | Null pointers | Nullable, with warnings | `null` | `null` and `undefined` |
| Data races | Ruled out | Possible | Possible | Possible | Rare, since JS is single-threaded |
| Proves your logic | Yes, built in | With outside tools | No | With outside tools | No |
| Libraries | Almost none | Huge | Huge | Huge | Huge |
| Effort to write | Highest, if you prove things | High | Low | Low | Lowest |

In C# terms, a contract is like `Debug.Assert` at the start and end of a method, except that it is proved for every possible input at build time and costs nothing at run time.

## Where to go next

- [The guide](https://github.com/anthropics/rattle/blob/main/rattle/docs/GUIDE.md), about 20 minutes of reading
- [The reference](https://github.com/anthropics/rattle/blob/main/rattle/docs/REFERENCE.md), for the detailed rules
- [The threat model](https://github.com/anthropics/rattle/blob/main/rattle/docs/THREAT_MODEL.md), for what a proof does and doesn't cover
