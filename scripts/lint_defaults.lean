import Lean
import TaxLean

/-!
Finds statements that leave out an argument with a default value.

A theorem about `f x` covers only the default of every argument of `f` that it leaves out. If `f`
gains a parameter with a default, the old theorems still build and cover less. This lists every
statement where a defaulted argument has its default value. A statement that means to use the
default goes in `allowed`, with the reason.

Run it with `lake env lean scripts/lint_defaults.lean`. It fails if it finds one that isn't
allowed.
-/

open Lean Meta

/-- Statements that are meant to use the default: the statement, the function, and why. -/
def allowed : List (Name × Name × String) := [
  (`TaxLean.Quebec.Verified.abatement, `TaxLean.Quebec.abate,
    "checks the 16.5% rate, so it is about an employee with no fund credit")
]

/-- The package whose statements are checked. -/
def package : Name := `TaxLean

/-- The arguments of `f` in `args` that have their default value. -/
partial def defaulted (ty : Expr) (args : Array Expr) (i : Nat := 0) : List Name :=
  match ty with
  | .forallE n d b _ =>
    if h : i < args.size then
      let hit := if d.isOptParam && args[i].consumeMData == d.appArg!.consumeMData then [n] else []
      hit ++ defaulted (b.instantiate1 args[i]) args (i + 1)
    else []
  | .mdata _ e => defaulted e args i
  | _ => []

/-- Every application in `e` that leaves a defaulted argument at its default. -/
partial def findIn (env : Environment) (e : Expr) : List (Name × Name) :=
  let here := match e.getAppFn with
    | .const c us =>
      match env.find? c with
      | some info =>
        (defaulted (info.type.instantiateLevelParams info.levelParams us) e.getAppArgs).map (c, ·)
      | none => []
    | _ => []
  let inner := match e with
    | .app f a => findIn env f ++ findIn env a
    | .lam _ d b _ | .forallE _ d b _ => findIn env d ++ findIn env b
    | .letE _ t v b _ => findIn env t ++ findIn env v ++ findIn env b
    | .mdata _ e | .proj _ _ e => findIn env e
    | _ => []
  -- An application `f a b` is also visited as `f a`; keep each finding once.
  match e with
  | .app .. => here ++ (inner.filter fun x => !here.contains x)
  | _ => inner

/-- Names that Lean makes, such as equation lemmas, are not statements. -/
def generated (n : Name) : Bool :=
  n.isInternalDetail || match n with
    | .str _ s => s.startsWith "eq_" || s.startsWith "_" || s.startsWith "match_" ||
        s ∈ ["inj", "injEq", "sizeOf_spec", "ext", "ext_iff", "noConfusion", "noConfusionType", "rec",
          "recOn", "casesOn", "below", "brecOn", "binductionOn", "ibelow", "mk", "fun_cases", "induct"]
    | _ => false

/-- The statement of a declaration: a theorem's type, a predicate's body, or the type of a
field of a structure that is a proposition. -/
def statement (info : ConstantInfo) : MetaM (Option Expr) := do
  match info with
  | .thmInfo t => pure t.type
  | .defnInfo d =>
    forallTelescope d.type fun _ b => do
      if b.isProp then pure d.value
      else if (← isProp b) then pure d.type
      else pure none
  | _ => pure none

#eval show MetaM Unit from do
  let env ← getEnv
  let mut found : Array String := #[]
  let mut seen : Nat := 0
  for (n, info) in env.constants.toList do
    unless package.isPrefixOf n do continue
    if generated n then continue
    let some mod := env.getModuleIdxFor? n | continue
    unless package.isPrefixOf env.header.moduleNames[mod.toNat]! do continue
    let some s ← statement info | continue
    seen := seen + 1
    for (f, p) in (findIn env s).eraseDups do
      if allowed.any fun (d, g, _) => d == n && g == f then continue
      found := found.push s!"{n}: `{f}` with `{p}` left at its default"
  if found.isEmpty then
    IO.println s!"{seen} statements, none leaves an argument at its default"
  else
    throwError "{found.size} statements leave an argument at its default:\n{"\n".intercalate found.toList}"
