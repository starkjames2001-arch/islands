# Soldiers on foot

One unit of the type `soldiers` is a team of six people with a rubber boat. Rules: `sim/infantry.gd` (`InfantryRules`). Numbers: `Rules.UNITS.soldiers`, `Rules.KITS.soldiers`. Pictures: `world/soldiers.gd`. Tests: `tests/test_infantry.gd`.

| | Tank | Soldiers |
|---|---|---|
| Price | 6 Steel, 3 Manpower, 3 Fuel | 3 Steel, 6 Manpower, 1 Fuel |
| Life | 110 | 90 (15 for each person) |
| Speed on land / water | 14 / 11 m/s, slow on steep ground | 7 / 13 m/s, they climb well |
| Good | open ground, gun towers | cover, trenches, steep islands |
| Bad | needs more Steel and Fuel | weak in the boat, slow on land |

## Weapons

- **Rifles**: soldiers and robots. Weak against armour.
- **Rockets**: tanks, boats, gun towers. Slow against soldiers.
- **Charges**: gun towers, trenches and buildings, from 10 m.

## Cover

What is left of the damage (`InfantryRules.cover`):

| Where | Part |
|---|---|
| In the rubber boat | 1.3 |
| They run or stand | 1.0 |
| Against a plane, in any cover | 0.85 |
| They lie on open ground (1.5 s without a step) | 0.75 |
| Behind a rock or a building that stands towards the enemy | 0.5 |
| In an own trench. The trench takes a part | 0.35 |

A soldier of the crew leads the team when more than two are free on the ship: then all damage is x 0.8. If the team is lost, this person can swim and wait for rescue, like all crew (docs/RESCUE.md).

With an enemy in reach, a team looks each 4 s for a trench, a rock or a building in 18 m from where the weapon still reaches, and fires from there.

## Islands

`Ent.lands()` is true for tanks and soldiers. Use it, and not `type == "tank"`, for all that is about driving on islands and taking them. A team counts like one tank in `IslandRules._capture`: the gun towers must fall first. A lifter takes a tank first, and soldiers when no tank is on board.

A medic heals the people who are left. New people join only near the ship.

The enemy starts with one team in its carrier and one guard on each of its islands, and trains more teams when it has Manpower left.
