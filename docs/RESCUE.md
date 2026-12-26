# Lost people at sea

People from a lost plane or tank are not dead at once. They wait 90 s at the place of the loss. Rules: `sim/swimmers.gd` (`SwimRules`).

## Rules
- **Near:** a gunboat, a lifter or the ship within 250 m takes them on board at once (`CrewRules.SAVE_NEAR`). They come home hurt after a while.
- **Far:** they are in the water, or they hide on the island. After 90 s they are lost. People lost later within 90 m join them, and the 90 s start again for all.
- **Rescue:** a gunboat or a lifter within 45 m, or the ship within 90 m, takes them on board in 3 s. It does not matter why it is there, and a driven boat can do it too. On land they come down to the coast, where a boat can stop.
- **Order:** right click on the orange mark, or its button "Send the gunboat". Nothing selected = the nearest one.
  An order of the player always comes first: a unit with an order never goes alone. Gunboats without an order within 400 m go alone, and go back.
- **Saved people** come home hurt and one step better at their job (at most Expert). Who was saved at once by a unit near him learns nothing from it. They tell about it one time, with the name of the boat. When somebody was not saved, a comrade speaks of it.
- They are still in the crew: nobody can take their place, and they do no job, until they are back or lost.
- The enemy does not shoot at them.
- The computer player of the test wars sends the nearest free gunboat or lifter that can be there in time.

## What the player sees
- One call for all people of one place and moment: "Greta Vogel is in the water near Maren. 90 s", with Show. At most one call in 20 s. No alarm sound.
- The mark (`ui/swimmers.gd`): names, seconds, and who can be there in time. In the 3D views it is one line of text.
- An orange raft, smoke, and a red light at night (`world/rafts.gd`).
- The goal line helps the first time in a war, and stands aside when the case is over.
- War log and end screen: moments, and the number "People saved".

## Data
`Sim.rafts`: [{id, x, z, isle, boat_x, boat_z, who: [ids], fresh: [ids without a call], born, until, grab}]. `Sim.swim`: {n, call, first, saved, lost}.
`Person.task == "swim"` with `back == INF`: not on the ship, for all other rules. `Person.saved`, `saved_by`. An order with the key `swim` = the id of the raft.
Everything is optional in a save. `Sim.rescue(id)` sends the nearest one, and returns "" or the reason why not.
Events: swim {names, new}, swim_call {text, x, z}, rescue {names, by, you}, swim_lost {names, jobs}.

