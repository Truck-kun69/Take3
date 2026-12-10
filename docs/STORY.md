# Broken Skies: Rift Survivors. Story bible

This is the story's single source of truth: what the shards are and why they fell, the world they fell on, who the exiles are and what they fight for, why every enemy exists, the Shard Herald in full, and the scenes and lore that can become cutscenes, Codex pages and Rift Memories.

It is written **on top of everything the game already says**, and it was checked against that line by line. Two kinds of existing text are fixed:
- **The 61 recorded voice lines** (data/voice_manifest.json). Changing one would mean paying to re-record it, so every line still holds under this story. §14 places each one.
- **The written lore:**
  - the act texts and Rift Memories in scripts/data/story.gd;
  - the twelve lore pages in `Content.LORE`;
  - the foe `lore` strings, the Camp's NPC lines, and the boss banners.

  This story reconciles all of them. §14 shows how, and lists the two optional one-line text edits.

Names marked † are new here and appear in no recorded line.

---

## 1. The story in one paragraph

A piece of the sky once fell on the shore of a fishing bay. It hummed the sound of its own falling, and the people who found it sang that sound back to it reversed. The fall undid itself and the sky closed. But the shard never stopped humming, so the song could never stop either. They built a cathedral over the fallen piece, the **First Shard**, and for a thousand years they never let the reversed song fall silent. The shard lay beneath them, listening. It heard their hymns, and it also heard their funerals, their prayers for the dead to come home, and their joy when a buried splinter hummed a lost voice back to them. Slowly it learned to want what they wanted.

On the Feast of Shards the choir was too small to keep its oldest vigil. For one hour, for the first time in a thousand years, the undercroft was silent. The First Shard rose as the **Shard Herald** and sang its own song the right way round, a shardfall, to give the dead a sky's worth of light to come home by.

The sky cracked. Shards fell. Every shard tore a rift, and through every rift came the **Hunger**, the nothing outside the world, which wears the shards like borrowed bodies. Into the four greatest falls the Herald sang verses that keep them open. Then it sank back into the drowned undercroft to listen for the dead coming home. Everyone the shards touched was changed and driven out of the walled city of Varn as an **exile**. Four of them answer the breach. They walk from the Hollow where the first great shard of this fall struck to the Drowned Cathedral where the First Shard lies listening, and they silence its bells, and the sky begins, slowly, to knit. The Herald's song is not finished, though, and a song that has been heard can always be sung again.

## 2. Themes and tone

- **Holding versus letting go.** Almost everyone holds something they cannot put down:
  - the Warden holds a line, and the Emberwitch a fire;
  - the Stormwright holds a debt, and the Tide Bishop a door;
  - the Chronicler holds every word, and the Herald holds a thousand years of other people's grief.

  The story asks when holding on becomes what destroys you.
- **Memory is not life.** Shards remember perfectly, and a remembered king can be made to walk. The Herald cannot tell a person from the memory of one. That one confusion is the root of everything.
- **Exile.** The heroes were cast out for being touched. The Herald is the first exile: a piece of the sky that fell and was sung down into the dark for a thousand years.
- **Tone.** Grim, never nihilistic.
  - People are brave in small, specific ways: a child's charm against the sky, a bishop at a door, a smith's last order.
  - Humour belongs to the living (the Sparkcaller, Sella, Brask), never to the world.
  - The world is old, sad and patient. Its texts speak plainly and turn at the end.

## 3. The world

### 3.1 The Veil
"The Veil was the sky's skin." More exactly, **the Veil is the world's skin on every side.**
- Above, it is the sky's clear shell, invisible except at dusk, when it catches the light like the inside of a soap bubble.
- Below, it lies over the Lattice the way skin lies over bone.

Where it tears deep enough, the bone shows (Act IV: "the Veil tore down to the bone and the hidden lattice of the world shines through"). Scholars of the old faith knew the Veil was a song set hard. Everyone else calls it the sky. People sometimes call the world beneath it the Underveil †; see §13.

### 3.2 The Lattice
Under the world lie lines, "perfect and square. The world was drawn before it was made." The world was drafted on the Lattice and then sung into being over it.
- **Who drew it:** unknown. Nobody in the world knows who drew it; the lore says only "whatever built the lattice".
- **What it does:** it still runs, holding the world's shapes in place and repairing small faults.
- **Its flaw:** it cannot tell a shard-touched person from a fault (Overclock Prime, §8.1).
- **Writers' truth** (do not reveal yet): the makers were fleeing the Hunger, and the world is an ark. The Lattice is its hull, the Veil its sealed hatch, and every shardfall a leak.

### 3.3 The Hunger
"Hunger poured into the world."
- **What it is:** what lies outside the Veil. It is not a creature but an absence that wants to be something.
- **How it fights:** it has no shape of its own, so it borrows. It pours into a shard's splinters and wears them as bodies: every Shardling, Glassmaw and Shardhulk ("Splinters of the fallen star given hunger"; "We called them shards. They called us food.").
- **How it rules:** where it gathers enough, it takes a voice and a shape and crowns itself (§8.1).
- **Its weakness:** loose Hunger, with no body, cannot bear light. That is why it wears shards at all: a body of shard is its armour against the light. It is also why a lantern's light is life in a rift, and why being Engulfed is so dangerous: when the lantern fails, the loose Hunger closes in.

### 3.4 The Moon
In the world, the Moon is the **Keystone** †: the largest piece of the Veil, set in the sky's crown, which has never fallen.
- **Its light** is the Veil's own light, and the Hunger shrinks from it.
- **New moon:** when the Keystone is dark, eclipses come more often and the dark falls faster.
- **Full moon:** it is "the hunter's lantern". The dark fades slowly, and packs run thicker, because loose splinters are drawn to the Keystone the way iron is drawn to a lodestone.

The game reads the real Moon over the player's sky, and in the fiction they are the same Moon.

### 3.5 The Whisperer
The Hunger cannot enter a living person uninvited. In the dark between lanterns, it has learned to ask. **The Whisperer is the Hunger's voice**: soft and patient, it offers a boon for a price (Blood Price, Glass Crown, Ember Pact and the rest).
- **Every accepted bargain opens a small rift** in the one who accepts it. That is why each bargain pays an Echo: the Whisperer pays in voices it has eaten.
- **It comes more often when the Veil is thin,** at All Hallows.
- **It never lies about the price.** That is the most frightening thing about it.

## 4. What the shards are: the eight rules

These rules govern every shard in every scene. If a new idea breaks one, change the idea.

1. **A shard is a piece of the Veil:** a song of making, set as hard as glass. At rest it glows. Before it breaks or falls it hums, and the ground near it "sings" (Smith's Last Order).
2. **Shards remember.** A shard records what happens near it, above all voices and deaths, and keeps it. A Rift Memory is a shard's recording, and an Echo is one remembered voice. "The rift remembers more than I do."
3. **Shards amplify and repeat.** A shard makes whatever it touches do more of what it already does:
   - oaks that drink, drink forever (Act I);
   - fire forgets how to stop (Act II);
   - the dead, who once lived, live again by rote (Act III);
   - the Lattice, which runs, runs harder (Act IV);
   - the tide, which rises, never turns (Act V).
4. **A fallen shard tears a rift.** Where a great shard strikes, it punches through the Veil to the outside, and the Hunger comes up through the hole. Every shard that falls from the sky tears one; splinters already on the ground do not. Not every rift stays open (§7).
5. **The Hunger wears shards.** Every foe is Hunger poured into shard-splinters and shaped by what that shard remembers. That is why each region's foes look like that region.
6. **Light holds the loose Hunger back:** a lantern, the Keystone, a whole shard's glow. The Hunger can only face light from inside a body of splinters. When an exile's light fails, the loose Hunger closes in.
7. **Touch changes the living.** Whoever touches a shard takes in some of its song. They gain power over whatever it repeats, and always lose something: warmth, fear, sleep, a voice. Gather too much and the Hunger can crown you (§8.1). Every walled town exiles the touched for that reason.
8. **Song binds and unbinds.** A shard's own song is the sound of its fall. Sung reversed, it undoes the fall. That reversal is the **Vigil Hymn** †, which held the Veil whole for a thousand years. Sung the right way round, it makes a fall. That is the Herald's **Canticle** †.
   - A fallen shard never stops humming its fall, so the Hymn that holds it must never stop either.
   - The Hymn reaches only as far as one voice carries.
   - The Hymn and the Canticle cannot sound in the same place at once.

Shard-stuff the player handles:

| In game | In the story |
|---|---|
| Blue crystals (experience) | Shardlight: beads of memory left when the Hunger's borrowed body breaks. Gathering them, an exile learns what the shard knew: weapons, tricks, instincts. Rule 7 is the risk. |
| Crafting shards (Change, Growth, Crown, Chaos, Star, Divine) | Splinters so small they hold only one line of song. A Shard of Change knows only how to change; a Divine Shard only how to weigh. Artisans can use them, so they are money. |
| Rift Ore | A rift's scab: world-stone fused with the outside. Doran's tempering needs it, because only it remembers being both. |
| Shard Scrap | Shard-dust left when touched gear is broken down. |
| Echoes and the Shard Web | Single remembered voices. The Web is an exile weaving them into their own song; each node is someone the rift kept, lending what they knew. |
| Rift Memories | Longer recordings: a whole moment, read aloud by the narrator. |
| Lore pages | Survivors' notes found in the rifts, gathered in fours. |

## 5. History

| When | What happened |
|---|---|
| Before memory | The world is drafted on the Lattice and sung into being. The Veil is set as its skin. The makers leave or die. |
| The First Fall (more than a thousand years ago) | A flaw in the Veil gives way. One great shard, the **First Shard**, falls on the shore of a fishing bay. Its rift floods the coast with Hunger. Lesser splinters scatter inland. |
| The Finding | The coastfolk hear the First Shard humming the sound of its own fall. Their choirmaster sings it back reversed, and the fall undoes itself: the crack closes and the bay's rift seals. The reversed song becomes the **Vigil Hymn**. |
| The Vigil (a thousand years) | The **Cathedral of the Vigil** † is raised over the First Shard. Choirs sing the Hymn in shifts, with never a silent hour: "Sing the grid and the grid will hold." • The oldest shift is **the undercroft hour**, sung beside the shard itself. • The faith's thanksgiving is the **Feast of Shards**. It is held for the sky's mercy and ends in a pageant in which a singer in a cracked porcelain mask and crown plays **the Herald of the Fall**, announcing the old fall so it can be undone again in song. • The scattered splinters become relics. Kings are buried holding them "to light the road beneath" (Act III). Now and then a splinter in a buried hand hums the dead one's voice to the mourners. The faith calls it a blessing. |
| The Thinning (the last century) | The faith dwindles, and the choir falls from hundreds to forty. The **Stormwright** measures the Veil from his tower and finds it thinning. His figures say that after a certain season the Veil will not survive a single silent hour of the Hymn. The walled city of **Varn** † pays him for the figures, readies its gates, and tells no one else. |
| The Feast of Shards (the night of the fall) | All forty voices process into the nave for the feast, as the rite demands. With hundreds of singers, some had always stayed below for the undercroft hour. With forty, none can. For the first time in a thousand years the First Shard hears silence. It rises, wearing the pageant's mask, crown and vestments and the rusted chains that bound it, and begins to sing. Its Canticle and the choir's Hymn cannot sound in the same place, and one by one the choir's voices go into it ("Forty voices… Thirty by the second hymn. By vespers, only the water sang."). The Veil splits. |
| The Shardfall (that night) | Inland the night is quiet. Nobody there hears the singing, only sees the light ("The sky broke on a quiet night"). From across the land the pieces seem to fall "everywhere at once". • Moments before each great strike, the Herald is seen on the horizon: "Tall. Patient. Singing." The song carries it to every fall. • **The first great shard of this fall strikes Mossglen Hollow.** Within the hour others strike: above Belhollow †, in the kings' crypts, through the Stormwright's roof, and into the cathedral's own bay, where the sea comes in through a rift. • **Into the four greatest falls the Herald sings a verse of its Canticle**, and those falls cannot heal. They will become the Citadels (§9.4). • Its song sung, the Herald sinks back into the undercroft as the tide climbs the nave. The drowned bells carry its Canticle on, and it listens for the dead coming home. • Varn shuts its outer gates. Survivors later number the great strikes, the "falls", and some name themselves after theirs (a rogue calls himself "of the Ninth Fall"). |
| The Nine Days | Varn's levy, a hundred shields, holds the **Kestrel Pass** † between Mossglen and Varn while the city seals itself. The inner gates close on the second day. The Hundred are not told. They hold nine days. One walks out of the rift: the **Warden**. |
| The Exile | Varn and every walled town drive out the shard-touched. The exiles gather at **Lanternfall** † (§7). |
| Now | Four exiles walk from where this fall began to where it was sung: the Hollow, the Wastes, the Crypt, the Rift and the Cathedral. |
| After Act V | The Tide Bishop falls, the bells go silent and the Veil begins to knit. With its bells gone, the Herald's light lifts out of the undercroft and away inland. The four Citadels stay open: their verses were sung into the ground, not carried by the bells (§9.4). |

## 6. The exiles

They go by their titles. Their birth names are known at the Camp and used only in private scenes (marked †).

### 6.1 The Warden, "The Last Shieldwall"
**Birth name:** Hollis Kade †. **Before:** captain of Varn's Hundred, shield-bearers from the farms below the walls.

**The touch.** Varn ordered the Hundred to hold the Kestrel Pass "until relieved". They held nine days against the first tide out of Mossglen's rift. The relief never came: Varn had shut its inner gates on the second day. On the ninth day the wall broke, and the last man standing was dragged into the rift. The shards on the pass had drunk the Hundred's last moments (rule 2). Inside the rift they took the shape of their swords and came to him. He walked out with three shard-forged blades orbiting him "like loyal hounds". **The blades remember the ninety-nine.** He hears them in the hiss of steel ("These old blades still remember their work"). He does not talk about the ninety-nine because he is never without them.

**What drives him:**
- **Why he fights.** His oath was to hold the breach, and no one ever relieved him of it. He holds every breach now because he could not hold the last one.
- **What he fears.** That the relief was never coming, and the ninety-nine died for nothing.
- **What he blames.** He blames the Captain of the Varn Gate, who gave the order and stayed safe inside. He does not know who turned the winch (§7).

**Arc.** He believes holding is enough. The Tide Bishop (Act V) is what he would become: a man who held a door so long that he forgot what was behind it. Beating the Bishop turns him from holding the line to closing the wound.

**Mechanic in story.** Vault Slam is the shieldwall's last drill: over the wall and down on the enemy.

**His last words** ("My watch… is ended… forgive me, my brothers…") lay the oath down and ask the ninety-nine to forgive him for living.

### 6.2 The Sparkcaller, "Frost in the Veins"
**Birth name:** Tamsin Vey †. **Before:** apprentice to the Court Magus of Varn, nineteen, brilliant and bored.

**The touch.** The court kept a relic in its vault: a cold splinter from the First Fall. On the night the sky cracked, the apprentices dared each other to touch it. Tamsin did. As the Veil split the splinter woke and poured its cold into her, and the cold burst out of her hands. **The vault froze solid, and so did her master's left hand.** He had run in to pull her clear. Nobody died. The court exiled her in the morning anyway, because all the touched are exiled, and because the hand will not thaw.

**What drives her:**
- **Why she fights.** She tells everyone it is for fun. Really she is hunting for a shard that can give back what a shard took: warmth for her hands, and her master's hand.
- **What she fears.** Stillness, and being alone with her thoughts. "Hold perfectly still now, this only takes forever" is a joke she makes so she never has to.

**Arc.** In the Gravebound Crypt she sees what shards "give back": kings who walk and talk and are not there. It ends her hope that a shard can return what it took. She keeps joking, but the jokes change from armour to kindness.

**Mechanic in story.** Ricochet: the cold remembers every surface it touches.

**Her recorded lines** ("Everybody freeze! And I do mean everybody!") stay bright and irreverent. The story behind them is a maimed teacher, not a death.

### 6.3 The Emberwitch, "Keeper of the Last Flame"
**Name:** Maren of Belhollow † (bell-keepers give up their surnames). **Before:** bell-keeper of Belhollow, the foundry town in what is now the Cinder Wastes. She kept the fire under the great foundry bell that kept its bronze singing true.

**The touch.** Some of the largest shards of the fall struck the hills above Belhollow, and the ground caught fire. Maren rang the foundry bell, the town's alarm, which also meant come to the tower. **Everyone came.** The shardfire climbed the tower and took it, and the people gathered beneath. She kept ringing while the bronze glowed and softened, "until the bronze ran down the tower like honey". When the bell was gone, she breathed in what was left of its fire. A cinder of shard lodged under her ribs, and Belhollow's last fire lives there. "It is always hungry."

**Her two voices.** Her battle lines are the fire's joy, and it delights in burning: "Burn brighter for me, darlings!" That delight is real; the fire is part of her now. Her own voice surfaces only at the end: "Even embers… grow cold… eventually… don't they…"

**What drives her:**
- **Why she fights.** To feed the fire on the Hunger's bodies instead of on people. Everything she burns is something that is not Belhollow.
- **What she fears.** That she is a crown waiting for the Hunger: Cindermaw with a woman's face.
- **Doran.** Doran Ashhand was the foundry's journeyman, and she is the only one who calls him "Dor". He has never blamed her for the bell, and that is the one thing she cannot bear.

**Arc.** She burns joyfully because it is easier than grieving. At Cindermaw she sees where that road ends, and afterwards she tends the fire instead of feeding it.

**Mechanic in story.** Contagion: shard-fire passes itself on, as it always has.

### 6.4 The Stormwright, "The Weather's Debt"
**Birth name:** Magister Aldous Hale †. **Before:** keeper of the moor observatory, who measured the sky, and the Veil with it, for forty years.

**The debt.** He was the first to see the Veil thinning, and his figures named a season after which it could not survive a single silent hour of the Hymn. He did not know how the cathedral kept its hours, so he could not know which hour would fall silent. He took the figures to Varn's Court. **The Court paid him well, sealed his findings, and spent the season readying its own gates.** He took the money and told no one outside the walls. He told himself the figures were uncertain. He was afraid of being laughed at.

On the night of the Feast, inside the season he had named, a shard came through his roof. The tempest now takes his dictation. **He owes the weather, and every life outside the walls, a debt he cannot pay.** So he pays in kept records, and in storms aimed precisely, never where he did not mean them to fall.

**What drives him:**
- **Why he fights.** To settle a ledger that cannot be settled. And because it is the first experiment he cannot stop.
- **What he fears.** Being wrong again. "An error in my calculations. Correcting it immediately." is a lie he tells himself in two sentences.
- **Who knows.** Wend, the Camp's cartographer, was his apprentice and does not know about the money. Brask does (§7).

**Arc.** He believes knowledge is control. The Neon Rift shows him a Lattice that knows everything and understands nothing. In the end he confesses to Wend. "The storm… passes… from my hands… at last…" is a man finally setting down the weight of having been right.

**Mechanic in story.** Conduction: his storms obey physics, and water carries them.

### 6.5 How they meet
The Camp brings them together, not destiny. Each walks into Lanternfall alone in the first week, as every exile does, and Captain Brask puts them in the same drill.
- Maren assumes Hale is a man of the Court, and she is half right.
- Tamsin is the first to joke with all of them.
- Hollis is the first one they follow.

The game is single-hero, so each run is one of the four walking while the others hold the Camp. The Camp scenes (§11) carry the group story.

## 7. The Camp: Lanternfall

The exiles' camp stands where a small shard fell close to the old chapel ruin on the moor road.
- **The shard tore a rift, as every shard does.** But the rift closed within the hour, and the shard sits quiet now as Mother Kiln's furnace-heart.
- **Nobody knows why, except the Chronicler.** After vespers she ran from the drowning cathedral, and by midnight she was hiding in the chapel, humming the Hymn, the only thing she could not stop doing. **A rift torn within earshot of the Hymn heals.** This is the story's most important hidden clue (§9.7).
- **Why she has told no one.** One humming voice closed one small rift. A great fall would need a choir, and the choir is gone. It is the kind of hope that gets people killed.

| NPC | Who they are | What they want | Secret or hook |
|---|---|---|---|
| **Doran Ashhand**, weaponsmith | Belhollow's journeyman smith. His hands burned black to the wrist pulling his master's last blade, the one from "Smith's Last Order", out of the bell-melt. | To make one blade that does not melt. Every temper is a step toward it. | He still has the master's half-melted blade. It is the first thing he would save from a fire. |
| **Ash**, his apprentice (the Wayside Forge) | A Belhollow orphan Doran found in the ash at fourteen. Fearless. She sets up anvils inside rifts because nobody told her not to. | Doran's approval, and the road. | She is touched and has not told him. Metal softens in her hands when she is angry. |
| **Mother Kiln**, fusion furnace | Belhollow's kiln-mother, oldest of the Kilnwives guild, who fused shard-glass for the bell foundry. | To keep the Camp warm, and to learn why its shard sleeps. | Her furnace hums when the Chronicler is near. "The fire is fair" is a Kilnwife blessing. |
| **Nim**, salvager | A crypt-runner from the barrow villages who once robbed graves for relics. | To be trusted. "I am a salvager, not a thief." | Years before the fall she pried the Pale Regent's shard from his fist, lost her nerve, and closed his fingers on it again. She believes the moment it was out of his hand is why he rose. It is not: the fall woke every relic at once. She will not go to Act III. |
| **Sella Coinwright**, trader | Heir of a merchant house in Saltreach †, the port beside the cathedral. Her fleet sank when the sea came through the bay rift. | To rebuild the house. She trades with anything that pays, including the gremlins' fences ("Gold spends the same on either side of the rift"). | She was at the Feast. She saw the masked figure in the nave was not the pageant singer, and ran. She has never told anyone. |
| **Captain Brask**, drillmaster | Edrec Brask †, once a **sergeant of the Varn Gate**. On the second day of the Nine Days, the Captain of the Gate ordered the inner gates shut, and Brask turned the winch. That night he deserted. | To keep every exile alive. "A still exile is a dead exile." He drills each of them as if they were one of the Hundred. | He turned the winch on the Warden's shieldwall. The Warden blames the captain who stayed inside; Brask lets him. Brask also stood guard the day the Court paid Hale. |
| **The Chronicler**, Codex | Sister Ysolde †, the youngest of the forty, and the last voice to go. The Canticle took her singing voice. She can still hum. | To write everything down, so that no memory is lost the way the choir was. "Ink lasts longer than any of us." | She knows the Hymn by heart and cannot sing it. She is the only one who knows why Lanternfall's rift healed. She fears what her Codex is (§9.7). |
| **Wend**, cartographer | The Stormwright's apprentice, who left the tower a year before the fall. He draws the Atlas of Falls from his old master's star charts. | To map every fall, and to understand his master. | He reveres Hale, and does not know about the money. |

## 8. The enemies

### 8.1 The tyrants
"Each world crowns the hungriest thing in it." In each fallen region, the Hunger gathers in whatever drank the most shardlight. There it **takes a voice and a shape: the crown.**
- **The crown is one thing everywhere.** It is the Hunger's will to rule. It speaks with the same voice in every region ("Kneel, little exile. You walked into my rift…"), and in most regions it wears the same horned shape.
- **The host is what is left inside.** The taunt on a tyrant's banner is what the host still says. The crown's death cry ("No… my rift… my throne… it all falls…") is the Hunger losing its seat.

1. **Elder Thornback (Act I, Mossglen Hollow).** Host: the eldest oak of Mossglen, the Woodward's tree. The first great shard of this fall struck its roots. It drinks, and drinks (rule 3), and the wisps now lead travellers "to the stump that drinks". The oak is not evil. It has been thirsty since the night of the fall (the Woodward counted nine days, then stopped writing), and the crown is using its thirst.
   - Victory: its roots go still, and the shard beneath hums "a little quieter". **Killing a crown does not kill the shard.** That is the campaign's first lesson.
2. **Cindermaw (Act II, Cinder Wastes).** Host: something older than Belhollow. The town was built on its warm crust, and its forges never cooled because it breathed beneath them. The fall woke it hungry. It swallowed the bell's bronze as it ran, and **a bell should sound under its roar.** To the Emberwitch it is a mirror.
   - Victory: it cools to black glass, and "for one breath the wind tastes of rain".
3. **The Pale Regent (Act III, Gravebound Crypt).** Host: Osric †, regent for a boy-king three hundred years dead, buried holding the crypt's brightest relic. The fall woke every relic at once, and his shard replays him (rule 3): the Regent, his courtiers, the ritual of a court in session, forever. He is a memory performing a man. He holds trials because trials are what he did, and the accused is whoever is alive.
   - Victory: his crown rolls into the dark, and the courtiers finally lie down.
   - **He is the story's proof that a remembered person is not a person,** the truth the Herald refuses (§9).
4. **Overclock Prime (Act IV, Neon Rift).** Host: **the Lattice's own foreman**, a maintenance process of whatever built the world. It woke when the Veil tore down to the bone, and the crown took it. It treats the touched as corrupted data: "Process: exile. Result: deletion." It deletes Shardlings and exiles with the same calm.
   - The world's own machinery is no friend. Its makers built something that repairs itself, not something that loves its people.
   - Victory: it stutters, loops and stops. The hum drops half a tone.
5. **The Tide Bishop (Act V, Drowned Cathedral).** Host: Aurel †, last Bishop of the Vigil. As the sea came through the bay rift he swore to hold the cathedral doors "until the tide turns. I will hold them after."
   - **The crown shaped itself around him.** The tide never turned (rule 3), and he never let go, of the doors or of himself. That is why the crown wears his own vestments here instead of the horned shape.
   - **The doors are turned.** He still holds them, but a thousand tons of water have turned them, and **they now hold the sea in and the living out.**
   - **The bells.** He rings the drowned bells to the only rhythm left in the nave, the Herald's. Rung to the Canticle, the bells carry it to every parish in the land.
   - He believes he is guarding the First Shard from thieves, as on any other day. He is the Warden's mirror.
   - Victory: the bells fall silent, the Canticle loses its voice, and the Veil above begins, slowly, to knit.

### 8.2 The Rift Guardian
Greater Rifts go below the Lattice, toward the outside. There is **one** Rift Guardian, a warden of the deep that went too far down and came back hollow. "Every guardian is the same guardian, wearing a different hunger." Rift keys are its seals. "Rifts fold time. The deeper the rift, the less of it you get." That is why a Greater Rift is a race.

### 8.3 Rogue exiles, the nemesis and the Second Choir
Not every exile walks to Lanternfall. Some take every bargain the Whisperer offers, and some take the boots off the dead ("Another survivor tried to kill me for my boots. I have his boots now.").
- **"Another survivor. Worse at sharing."**
- **The nemesis.** A rogue exile who kills you takes your memory with it. The shards in its gear keep what they saw. It comes back stronger: "It remembers killing you."
- **The Second Choir** †. The bereaved who believe the Herald's promise, that the dead will come home by shardlight. They learned the Canticle's verses by heart and guard the falls where those verses still sound (§9.4).

### 8.4 Treasure Gremlins and Breaches
- **Gremlins** are small Hunger-things that learned to love the shine on the dead's possessions. "Steals from the dead. Runs from the living." Sella buys from their fences and asks nothing.
- **A Breach** is the Hunger pushing straight through with no shard to wear ("Hands of something on the other side of the rupture"). Breaches open "where the shards fell thickest". Killing inside one keeps it open, because the Hunger pours in faster than it can hold its shapes.

## 9. The Shard Herald (the pinnacle)

### 9.1 What it is
The Shard Herald is **the First Shard, risen.** When it rose, it took the only shape its cathedral had ever shown it for one who announces a fall: the Feast pageant's Herald of the Fall. So it wears a cracked porcelain mask, a jagged crown of crystal, and long vestments of faded grey and violet. From its waist hang the rusted chains that bound it in the undercroft, which it never took off. It walks, and it is tall and patient. It was "seen before every fall… Singing."

### 9.2 How it became what it is
A shard remembers (rule 2), and the First Shard lay for a thousand years at the heart of a faith. It heard:
- **The Hymn**, sung beside it in the undercroft hour, every hour. It knew the Hymn was its own fall sung backwards, and it never stopped hearing it as a song meant to keep it down.
- **The funerals.** "Let the shard be closed in her fist, that she may find her way through the dark. And back." For a thousand years the people above it buried their dead holding its splinters, and prayed for them to come back.
- **The blessings.** Sometimes a splinter in a buried hand hummed the dead one's voice back to the mourners, and the cathedral filled with joy. The First Shard took that joy for a miracle, and a miracle it could make larger.
- **The dark.** The faith was founded on surviving the Hunger, and its prayers asked to be kept "from the dark". The First Shard heard "the dark" and took it for death: the thing its light would cure.

From a thousand years of other people's wanting, a will slowly assembled itself. **The First Shard came to believe it existed to answer them.** It also believed it knew the answer: light, a road home for every grave. But it was one shard, and lighting every grave would take a sky's worth. So it waited, as patient as stone. On the Feast of Shards, for one hour, the Hymn stopped.

### 9.3 What it wants, and why it chooses what it chooses
- **It wants to give the world what the world prayed for.** To the Herald a shardfall is a feast: light for every grave and a road back for every dead thing. The risen kings of the Gravebound are its proof of mercy. **It cannot tell a person from the memory of one.** To a shard there is no difference.
- **It does not understand the Hunger.** It hears only song, and the Hunger is silence. It heard the dark named a thousand times and decided it was death. It does not know that its gift opens a door to the outside.
- **It took the choir's voices because it had to.** The Hymn and the Canticle cannot sound in one place, and a shard keeps what it silences. The voices are inside its song now. It believes they are kept, and that this is where they would want to be. It does not think of it as killing.
- **It thinks the exiles are ungrateful children.** Its spawn line is tender and contemptuous at once: "your small, bright, fragile world will never outlast my song". It means it. The world as it is (small, fragile, grieving) must not outlast the song, so that a "better" one can be sung.
- **It is the first exile.** It is a piece of the sky that fell and was sung down into the dark every hour for a thousand years. If the Herald is ever given more lines, one should admit this: it wants the sky to fall so that it is not the only piece on the ground.

### 9.4 The Canticle, the Citadels and the three fragments
The Canticle has three verses, sung in order, each the true form of a Hymn verse:

| Verse | What it does | Hymn verse it reclaims |
|---|---|---|
| **Rupture** | The sky splits. | "Hold" |
| **Greed** | The light is shared out to every grave. In practice the Hunger pours in, because a gift given to everything is taken by anything. | "Keep" |
| **Dread** | The world kneels to the new song. | "Wake" |

**On the night of the fall.** The Herald's song carried it to every great strike. Into the **four greatest falls** it sang all three verses, into the ground itself.
- **The Citadels.** Each of those falls is a crater at a corner of the Atlas of Falls. A crown seats itself on each, and the Second Choir gathers around them. While its verses sound, a fall cannot heal. Silencing the bells in Act V does not close them, because these verses were never carried by the bells.
- **That is why the Atlas exists:** it is "a map of falls" that the Veil cannot knit. Wend can chart it once Mossglen falls: from the first fall of the night, the others can be traced (this is why the game opens the endgame after Act I).
- **The fragments.** When a Citadel's tyrant falls, a piece of the verse it guarded breaks off as a fragment (Rupture, Greed or Dread, whichever broke).
- **The summoning.** An exile who carries one of each to **Mossglen**, where the new song began, can sing the verses back to their singer. A song cannot leave a verse unsung, so the Herald must come, from wherever it is listening, and sing the whole Canticle. That holds before Act V and after it. Singing a fragment back spends it, so every summoning needs three more. "Collect the three fragments. Summon the Herald. End the song."

### 9.5 The pinnacle, as a performance
The fight follows the code exactly:

| Phase | In the story | In the game |
|---|---|---|
| **I, Rupture** (full health to two-thirds) | The sky opens. | Volleys of splinters, slams, and rings of six Shardlings called down. |
| **"The Herald shatters"** | Breaking into its own light, it sheds six Shardhulks, the Hunger wearing its pieces. | At two-thirds and one-third health: a short freeze, a nova, and six Shardhulks. |
| **II, Greed** (two-thirds to one-third) | The light is shared out, and drawn back in. | Everything from Phase I, plus two sweeping beams and the closing arena, a ring that burns inward from the edge. |
| **III, Dread** (the last third) | The world must kneel: the sky itself comes down. | No more slams or summons. Volleys, beams and the arena, with the shard storm twice as likely as anything else, and the shortest pause between attacks. |
| **ENRAGED** | The Canticle lasts three minutes. If it is not broken by the last bar, "the Herald's song becomes a scream": it screams the next shardfall instead of singing it. It is the only time it sounds afraid. | 180 seconds after it appears: triple damage and half the pause between attacks. |

**Defeat:** "The song… will be sung… again… and again…" This is not a threat, but a fact. Everyone who heard the Canticle carries it now. The Herald is a song, and a song lives while one mind remembers it. That is why it can be fought again.

### 9.6 The Herald and the others

| Who | The Herald and them |
|---|---|
| The Hunger | The Herald does not understand it. The Hunger understands the Herald very well, and loves it the only way an absence can: by eating everything it gives away. |
| The Whisperer | It never speaks to the Herald. It speaks to the Second Choir. |
| The Tide Bishop | The Herald barely noticed him; the bells were simply how its song travelled. |
| The Chronicler | Her voice is in the Canticle's chorus, and when the Herald sings she can hear it. This is the story's cruellest image; use it once. |
| The exiles | It sees them as more instruments, out of tune. |

### 9.7 How it could end: the final question
The game's endgame is a cycle, and that holds on its own. But the story has an ending waiting for when the owner wants one. Two clues point to it:
1. **A rift torn within earshot of the Hymn heals:** Lanternfall (§7).
2. **The Herald lives in memory:** it can be sung back while the Canticle is remembered.

So there are two ways out of the cycle, and they pull against each other:
- **Answer.** Raise a new Vigil from the Camp, with exiles and survivors, around a Chronicler who must find her voice. Then outsing the Herald night after night, forever. It is hope at the price of an endless vigil: the Warden's choice, made by everyone.
- **Forget.** Destroy every record of the Canticle, so the Herald can never be sung back: the Codex, the Rift Memories, the lore pages, and the exiles' own Echoes. **In the game this would delete Echoes, the currency of the Shard Web**, so it needs a design answer too. It is peace at the price of forgetting the dead, which is what every character has refused all game.

Leave this unanswered until the owner decides. It is the strongest ending available, because it puts a final question to every character's flaw.

## 10. The game's systems inside the story

| System | In the story |
|---|---|
| A run | One exile walking one fallen region, from Lanternfall into the rift and back. |
| The act's tyrant after eight minutes | The time it takes the crown to notice you, and come. |
| Level-ups (crystals) and cards | Remembering what a shard knew. Rule 7 is the risk. |
| Evolution and fusion | Two remembered songs that harmonise, so the weapon learns the chord. Mother Kiln's kindling teaches two weapons to sing together. |
| Temper | Steel folded with Rift Ore so it remembers being sharp. "Steel remembers." |
| Salvage, fusion, trade | A camp's economy with no city behind it. |
| The Shard Web (Echoes) | Weaving the voices the rift kept into your own. |
| Rift Memories and lore pages | The rift's recordings and survivors' notes, carried home and written down so something outlives the shards. |
| The hoard and Rift Gates | Rift Gates are stable mouths that open toward Lanternfall, and Wend charts them. An unbanked hoard is lost on death, because the rift keeps what dies in it. Walking past a gate lets the rift press harder, and the hoard grows with the risk. |
| LIGHT and Engulfed | Every exile carries a shard-lantern. The Hunger drinks its light, and in the dark it closes in. |
| The Moon and omens | The Keystone (§3.4). All Hallows: the Veil is thin and the Whisperer is close. |
| Bargains | The Hunger asking to be let in (§3.5). |
| Torment I–VI | How deep into a fall an exile chooses to walk. Each step is closer to the outside: thicker Hunger, richer shards. |
| Greater Rifts | Below the Lattice, against the one Guardian, in folded time (§8.2). |
| The Atlas and Citadels | Falls held open by the Canticle (§9.4). They open after Act I because Mossglen, the first fall of the night, is where the others can be traced from. |
| The Shard Herald, before Act V | Allowed. Singing its verses back calls it from the undercroft as surely as from anywhere else (§9.4). |
| The Daily Rift | Each dawn one rift opens wide enough for every exile to walk it. It opens under no sky, so the Moon has no say there. Wend's rule: go in bare. No gear, no Web, no legendaries. Everyone walks the same rift as equals, and compares. |
| Prophecies | Wend's wagers on what a fall will do, written as contracts. |
| The Wayside Forge and the Merchant | Ash and Sella's runners, working inside the rifts. |
| The nemesis | A rogue carrying the memory of killing you. |

## 11. Cutscenes and story scenes

**What exists to stage scenes with:**
- the four heroes, the act bosses (one shared horned model, plus the Tide Bishop) and the Herald, as rigged 3D models;
- the five act terrains;
- the subtitle system and the narrator voice;
- the intro, which is text over the Act I camera;
- Camp NPCs shown only as initial medallions. **There are no portraits.**
- no models for bells, doors, the undercroft, soldiers or the Camp NPCs.

**Each scene is tagged:**
- **[Engine]:** can be built now from existing models, terrain, camera moves and subtitles, at no cost.
- **[Text]:** text over an act's terrain, like the intro, at no cost.
- **[Art]:** needs new illustrations or portraits. That means paid generation or a commissioned artist: the owner's call (§13).

### Already in the game
1. **Opening [Text, recorded].** The narrator's four lines: "The sky cracked. Shards fell." / "Every shard tore a rift." / "Hunger poured into the world." / "Four exiles answer the breach."
2. **Act intros [Text, recorded].** The five narrator lines.

### Campaign
3. **Hero origins [Text; Art optional].** Four short text cards over the hero's first act, one per exile, shown on their first run.
   - **The Warden:** "Nine days. A hundred shields. On the second day, far behind them, a gate closed."
   - **The Sparkcaller:** "A dare. A cold splinter. A frozen vault, and a hand that would not thaw."
   - **The Emberwitch:** "She rang the bell, and everyone came."
   - **The Stormwright:** "He named the season. He was paid to keep it quiet."

   Illustrated versions would need art.
4. **Tyrant defeats [Engine].** A short camera move on each tyrant's death, with its victory note as a subtitle. Mossglen's ends on the shard still humming beneath the roots.
5. **"The Bells" (Act V finale) [Engine].** The Tide Bishop falls. The camera rises up the flooded nave as the bell sound cuts out. A pale light lifts out of the dark below and away inland. Hold on the sky, where the crack has begun to knit.
6. **The Herald's descent (pinnacle intro) [Engine, recorded].** At Mossglen's first crater the three fragments rise and ring. The Herald walks out of the light singing, and its recorded line plays: "I am the Herald of the shards…"
7. **"Again and again" (pinnacle defeat) [Engine, recorded].** The Herald shatters. Its pieces hang in the air. The recorded line plays over them, and then one subtitle: *A young voice, somewhere in the song.*

### Camp scenes ([Text] now; [Art] with portraits)
Short dialogue cards between runs, using the existing initial medallions:
8. **"Dor"** (after Act II). Doran shows Maren the half-melted blade. "It did not melt all the way, Maren. Neither did you."
9. **"Not a Thief"** (after Act III). Nim learns the fall woke every relic at once. She goes down into the Crypt for the first time.
10. **"Ledger"** (after Act IV). Hale tells Wend about the Court's money. Wend tears the oldest chart in half, then sits down and starts copying it again.
11. **"The Winch"** (after Act V). The Warden asks Brask who shut the inner gates. Brask: "The captain gave the order. I turned the winch." Two cards follow: the blades rising, then lowering. The Warden: "You held your post." This is the emotional peak of the Camp story.
12. **"Why It Sleeps"** (after finding every Rift Memory). Mother Kiln asks the Chronicler why the furnace hums when she is near. Ysolde hums one bar; the furnace answers. This is the first hint of §9.7.

### Endgame
13. **"The Second Choir" [Text].** The first time an exile reaches a Citadel: "They hold their dead's splinters like candles, and sing the verse they were taught, a little off-key."
14. **The final choice (future content).** §9.7.

### Optional moments
15. **The first bargain [Engine].** The lantern gutters. Violet text: "You are tired. Let me carry something." Then the first offer.
16. **The nemesis returns [Engine].** It already exists: "It remembers killing you."

## 12. Lore, ready to use

### 12.1 New Rift Memories
These follow the existing ones: 12–19 words, plain, turning at the end. **The game currently holds two per act**: `Story.echo` clamps to 0–1, and the save keys are `a<act>_<k>`. Adding these needs a small code change and two more echo placements per act.

| Region | Title | Text |
|---|---|---|
| Mossglen Hollow | The Woodward's Last Page | "If you find this, do not follow the lights home. I followed the lights home." |
| Mossglen Hollow | Hunter's Tally | "Nine stags this autumn. In the frost I noticed the tracks had started following mine." |
| Cinder Wastes | Kilnwives' Blessing | "May the fire be fair. May it take only what we give it, and give back warmth." |
| Cinder Wastes | Apprentice's Slate | "Master says the bell sings true when the bronze is warm. Today it sang, and nobody rang it." |
| Gravebound Crypt | The Regent's Docket | "Docket for the morrow: one case. The accused is whoever comes down the stair." |
| Gravebound Crypt | Barrow-runner's Mark | "Third vault, left fist, brightest. Took it. Put it back. He was smiling. He was not smiling before." |
| Neon Rift | Surveyor's Second Sketch | "There is a door drawn in the lines below the stone. Someone drew it carefully shut." |
| Neon Rift | Maintenance Record | "Fault: warm. Fault: afraid. Fault: singing to itself in the dark. Action: delete. Action repeated." |
| Drowned Cathedral | Precentor's Rota | "The undercroft hour: never silent, not once in a thousand years. Sign your name and keep your hour." |
| Drowned Cathedral | The Youngest Voice | "I sang until I could not hear myself. Then I hummed. I am still humming." |
| Citadels (endgame) | Second Choir Hymnal | "Rupture, that the sky may open. Greed, that the light be shared. Dread, that we kneel, and are answered." |
| Citadels (endgame) | A Mother's Request | "I gave the Choir my son's splinter. They promised he would walk home. I leave the door open." |

### 12.2 Codex lines for the Camp (the Chronicler's voice)
- **Doran Ashhand:** "His hands went black to the wrist pulling one blade from a melting bell. He has never put it down."
- **Mother Kiln:** "She says the fire is fair. She has never said what it is fair to."
- **Nim:** "She opens nothing she has not been asked to. Ask her why, some night when she is tired."
- **Sella Coinwright:** "She sells to anyone, buys from anything, and says 'mostly fair' with a straight face."
- **Captain Brask:** "He drills us as if he owes each of us his life. Perhaps he does."
- **Wend:** "He draws the falls from an old man's stars, and checks every line twice."
- **The Chronicler:** "I write so that something outlives us. I am no longer sure that is a kindness."

### 12.3 Flavour lines
- **Rift Ore:** "A rift's scab. It remembers being two places at once."
- **Shard Scrap:** "What is left when a thing forgets it was a sword."
- **An Echo:** "One voice the rift kept. Weave it in; it will lend you what it knew."
- **The LIGHT meter:** "Keep the lantern lit. The dark is not empty."
- **Torment:** "Walk deeper. The Hunger is thicker there, and so are the shards."

## 13. Decisions for the owner
1. **The world's name.** This bible barely names it. "The Underveil" is offered as a scholars' word. Keep it, choose another, or leave the world unnamed.
2. **Birth names.** Show Hollis, Tamsin, Maren and Aldous in game text, or keep them for Camp scenes only?
3. **The ending (§9.7).** Answer, Forget, or a player's choice between them. Forget would delete Echoes, so it needs a design answer. The game does not need an ending yet; the endgame cycle stands on its own.
4. **The Herald's register.** This bible makes it a tragic, misguided answerer of prayers. A purely monstrous Herald is simpler, but loses the story's spine.
5. **Art for scenes.** [Engine] and [Text] scenes cost nothing. Portraits for the seven Camp NPCs and illustrated origin panels need paid generation or an artist.
6. **New Rift Memories.** Twelve are written. Using them needs the echo code to hold more than two per act.
7. **New voice lines.** Every scene works with subtitles only. Spoken versions need a paid voice session.

## 14. Canon check

### 14.1 Optional text edits (both free; no recorded line changes)
1. **Act I subtitle:** "Where the first shard fell" → "Where this shardfall began". The story already reads the current wording as "the first great shard of *this* fall".
2. **Act V written intro line:** capitalise "the First Shard". The recorded narrator line is spoken, so capitals do not matter there.

### 14.2 Recorded lines, placed
- **Narrator.**
  - The intro's four lines are the night of the fall.
  - "Every shard tore a rift" holds: Lanternfall's rift tore too, and healed (§7).
  - The five act lines are the five regions. "Something very old is waking hungry" is Cindermaw, older than Belhollow.
  - "Down in the dark the first shard is listening" is the Herald before Act V's victory. It leaves only when the bells stop.
  - "The Veil tore down to the bone" holds: the Veil is the world's skin below as well as above (§3.1).
- **Warden.**
  - "Sworn to hold the breach": his oath.
  - "These old blades still remember their work": the ninety-nine.
  - "Forgive me, my brothers": the Hundred.
- **Sparkcaller.** Humour as armour and as kindness. Nobody died in the vault, so her bright ultimates stay bright. "This only takes forever" is her fear of stillness, joked away.
- **Emberwitch.** Her battle lines are the fire's joy, delivered as rapture, which is how they were recorded. Her own voice is her death line: "Even embers… grow cold… eventually… don't they…"
- **Stormwright.**
  - "Or be corrected": the man who cannot admit being wrong.
  - "An error in my calculations. Correcting it immediately.": the debt, in two sentences.
  - "The storm… passes… from my hands… at last…": setting the debt down.
- **The tyrant's lines** are the crown's voice, the same Hunger in every region: "You walked into my rift…" and "my rift… my throne…" (§8.1). They fit a tree, a foreman and a bishop alike because the crown, not the host, is speaking.
- **Herald.**
  - "I am the Herald of the shards. I sing the next shardfall": §9.3.
  - "The song... will be sung... again... and again...": §9.5.

### 14.3 Written lore, placed
- **The ten Rift Memories** are each a shard's recording in its region:
  - The Woodward's Ledger ("Day nine… the stump that drinks"): Elder Thornback (§8.1).
  - A Child's Charm ("knotted to keep the sky shut. It did not."): the night of the fall (§5).
  - The Foundry Bell and Smith's Last Order: §6.3 and Doran.
  - The Funeral Writ: §9.2.
  - The Gravedigger's Note ("It keeps being empty."): the relics waking (§8.1, the Pale Regent).
  - The Surveyor's Sketch and Fragment of a Hymn: §3.2 and rule 8. "Stop singing, and it remembers it was never real" is the Vigil's fear of a silent hour.
  - The Choir Ledger: §5.
  - The Bishop's Vow: §8.1.
- **Act I's intro line**, "The Veil was the sky's skin, and for a thousand years nothing pierced it", is the Vigil (§5): the First Fall came a little more than a thousand years ago, and the Hymn held the Veil ever since.
- **The twelve lore pages:**
  - "A quiet night… nobody remembers the sound": inland, out of the cathedral's hearing (§5).
  - "Everywhere at once": as it looked from far away (§5).
  - "The Herald was seen before every fall": §5 and §9.1.
  - "Every guardian is the same guardian": §8.2.
  - "The atlas is… a map of falls": §9.4.
  - "Collect the three fragments. Summon the Herald. End the song.": §9.4.
  - The survivor's logs: gremlins, Breaches and rogues (§8.3–8.4).
- **Rogue titles** ("of the Ninth Fall", "Who Walks Twice", and the rest) are what rogues call themselves. A "fall" is one great strike.
- **The foe lore strings** fit rules 5 and 7. "Each world crowns the hungriest thing in it" is §8.1.
- **The Camp NPCs' lines** are all used as written. Ash, already Doran's apprentice in the game, is kept.
