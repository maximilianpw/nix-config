# Skills every agent gets. Repositories are pinned in ./npins; `make
# update-skills` moves them.
let
  pins = import ./npins;

  from = pin: directory: include: {
    path = "${pin}/${directory}";
    inherit include;
  };
in {
  mine = {
    path = pins.agent-skills;
    # Maintains that repository; of no use anywhere else. Its opencode-skills/
    # directory goes to OpenCode alone (modules/cliproxyapi/home.nix).
    exclude = ["update-upstream-skills"];
  };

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
  show-me = "${pins.humanlayer-skills}/plugins/show-me/skills/show-me";
  typesafe-ai = "${pins.typesafe-ai-skills}/skills/typesafe-ai";
  unslop = "${pins.cursor-plugins}/harness/pstack/claude-code/skills/unslop";
}
