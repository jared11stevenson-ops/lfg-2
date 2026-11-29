# Simulation design: what the living world should be, and where it stands

## Vision
A world where nobody is scripted. Bodies evolve under real pressures; a few lineages wake into culture; each wakes up *as what it is*
(an ant colony is not a mole barony is not a spider web-lattice) and climbs from foraging toward a far-future technology by its own route,
all the while seeking dominion by trade, force or invention. The world pushes back: climate shocks, plagues, famine, rivals, its own people's strain.

## Layers (and status)
1. **Ecology** (built): plants -> herbivores -> predators, soil-fauna prey pool, assimilation losses, Holling-III prey refuge, size-dependent space limits, trophic seeding.
2. **Evolution** (built): selection + drift on 48 genes, speciation, niche-dependent cognition benefits (no universal "smart is better"), a bioluminescence gene.
3. **Shocks** (built this pass): droughts, floods, cold snaps, heat waves, volcanic winters, species-targeted plagues (dense herds hit hardest, industrial medicine halves it), rare impacts. Per-region plant shock and a global temperature offset that decay.
4. **Minds -> cultures** (built): multi-trait cognition gate and ratchet; one dawn per new culture, harder per existing culture of the same lineage.
5. **Societies** (built): per-lineage profiles from real behaviour (docs/STUDY_NOTES_SOCIETIES.md): governance (queen / pair / elders / alpha / chorus / matriline / none),
   growth style, war style, economy multipliers, six named innovations per era, habitual tool focus, ambition prior.
6. **Eras** (built): Primitive -> Settled -> Engineered -> Industrial -> Electric -> Orbital -> Ascendant. Time alone does not advance a culture; it needs invented tools, including one from the previous era.
7. **Branching technology** (built): five material routes by anatomy (thermal, biological, hydraulic, subterranean, aerial) with 22 processed materials and 11 era-gated functions evaluated from material properties.
8. **Ambition and dominion** (built): economic (wealth, vassals, buying land), military (raids, annexation), technological (faster research, tech supremacy). Hegemony by land share or tech lead; the world turns on a hegemon.
9. **Strain and civil war** (built this pass): unrest from overreach (cohesion depends on governance), famine and vassalage; schism splits a culture into feuding halves.
10. **Diplomacy** (built this pass): trade income between friendly neighbours, alliances (sworn at high relations, broken when they cool), allies join wars, common enemies unite rivals.
11. **Domestication** (built this pass): farming peoples keep gentle small species that feed them and are bred toward tameness.
12. **Chronicle** (built this pass): readable history of the world.

## Not built yet (next)
- Hunting/overharvest feedback on prey species, deforestation by era, and ecological collapse as a civilisation-ending cause beyond pollution.
- Disease among civilisations (spread along trade routes), religion/ideology as a culture trait with its own conflicts.
- Species-specific buildings and visuals for the late eras; HUD surfaces for era, ambition, alliances and hegemon.
- Player agency inside the sim (influence, diplomacy, sabotage) beyond the current play-layer interactions.
- Calibration: the numeric profile values are judgment from the study notes, not data; the Oracle should be used to retune pace (era timing), war frequency and civ count.

## How it is checked
`tools/sim_diag.gd` (ecology), `civ_curve.gd` (emergence/eras), `society_report.gd` (do societies differ), `chronicle.gd` (history), unit tests in `tests/test_eras.gd`, `test_societies.gd`, `test_world_dynamics.gd`.
