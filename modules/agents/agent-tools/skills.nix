# Skills every agent gets. Repositories are pinned in ./npins; `make update`
# moves them.
let
  pins = import ./npins;

  from = pin: directory: include: {
    path = "${pin}/${directory}";
    inherit include;
  };
in {
  # Only the published skills/: .agents/ maintains that repository, and
  # opencode-skills/ goes to OpenCode alone (modules/agents/cliproxyapi/home.nix).
  mine = "${pins.agent-skills}/skills";

  bro = from pins.bro "skills" ["bro"];
  emilkowalski = from pins.emilkowalski-skills "skills" ["emil-design-eng"];
  improve = "${pins.shadcn-improve}/skills/improve";
  jakubkrehel = from pins.jakubkrehel-skills "skills" ["better-ui"];
  janestreet = "${pins.janestreet-skills}/socratic-tutor";
  # The repository repeats these under one directory per harness; `core` is
  # the harness-neutral copy.
  plannotator = from pins.plannotator "apps/skills/core" [
    "plannotator"
    "plannotator-annotate"
    "plannotator-inbox"
    "plannotator-last"
    "plannotator-review"
  ];
  planetscale = pins.planetscale-skills;
  # The stub `rex skill setup` writes, kept byte for byte so `rex skill status`
  # still reads it as current. It only defers to the installed rex command, so
  # it needs replacing only when Rex changes the stub format.
  rex = ../../terminal/rex/agent-skill;
  show-me = "${pins.humanlayer-skills}/plugins/show-me/skills/show-me";
  typesafe-ai = "${pins.typesafe-ai-skills}/skills/typesafe-ai";
  unslop = "${pins.cursor-plugins}/harness/pstack/claude-code/skills/unslop";
}
