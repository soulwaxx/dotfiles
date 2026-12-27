# Specialized subagents shared by pi (modules/pi.nix) and Pi Roam
# (modules/pi-roam). Each harness renders its own tool lists from `web` and
# `write`. `mkPrompt` takes the harness's skills directory.
{ lib, config }:
let
  models = config.dotfiles.pi.subagentModels;
  mkPrompt =
    name: intro: skillsDir:
    lib.optionalString (intro != null) "${intro skillsDir}\n\n"
    + builtins.readFile (../../config/shared/agents + "/${name}.md");
in
lib.mapAttrs
  (
    name: agent:
    removeAttrs agent [ "intro" ]
    // {
      mkPrompt = mkPrompt name (agent.intro or null);
    }
  )
  {
    scout = {
      description = "Use for read-only codebase investigation that traces behavior, locates relevant files, callers, and tests, and returns cited evidence.";
      model = models.scout;
      thinking = "low";
      web = false;
      write = false;
    };
    reviewer = {
      description = "Use for read-only diff reviews against an explicit fixed point, or current-state audits of named files, configuration, or behavior against supplied criteria.";
      # Agents preload no skills, so point them at the skill files they need.
      intro =
        skillsDir:
        "For diff reviews only, read ${skillsDir}/code-review/SKILL.md and follow it as the review contract.";
      model = models.reviewer;
      thinking = "high";
      web = false;
      write = false;
    };
    researcher = {
      description = "Use for read-only local and web research on a bounded question; return inspected primary-source citations, findings, and unknowns without editing or publishing.";
      intro =
        skillsDir:
        "Read ${skillsDir}/research/SKILL.md for its sourcing and verification rules. Return the brief in your response; do not follow its file-writing steps.";
      model = models.worker;
      thinking = "high";
      web = true;
      write = false;
    };
    infra-reviewer = {
      description = "Use for read-only operational-risk review of Terraform/OpenTofu, Kubernetes/GitOps, and infrastructure security; verify official docs and report evidence-backed findings without applying changes.";
      intro =
        skillsDir:
        "Read ${skillsDir}/infra-review/SKILL.md and follow it as the review contract.${config.dotfiles.claudePlugins.kubernetesSkillHint}";
      model = models.reviewer;
      thinking = "high";
      web = true;
      write = false;
    };
    worker = {
      description = "Use for an already well-scoped implementation task with clear success criteria; make minimal edits and run focused verification.";
      model = models.worker;
      thinking = "high";
      web = true;
      write = true;
    };
  }
