extends RefCounted
## Original Dhaka Velocity personal-story content.
## Story scenes are data-driven so dialogue, objectives and rewards can be tuned independently.

const ARC_NAMES: Array[String] = [
	"HOMEFRONT",
	"THE LAST LAP",
	"DEBTS OF THE RIVER"
]

static func get_arc_name(character_index: int) -> String:
	return ARC_NAMES[clampi(character_index, 0, ARC_NAMES.size() - 1)]


static func get_missions(character_index: int, home_position: Vector3) -> Array[Dictionary]:
	match character_index:
		0:
			return [
				{"chapter": 1, "title": "A FAMILY FAVOUR", "detail": "Collect a sealed parcel from the neighbourhood shop before the evening rush.", "briefing": "MARCUS: My sister called twice. Something is wrong at home. First, I need to collect the parcel she left at the corner shop.", "completion": "SHOPKEEPER: Your sister said not to trust the first person who asks about this parcel. Keep it close.", "interaction": "Tap INTERACT to collect the sealed family parcel from the shopkeeper.", "prop_asset": "Dhaka_Story_Parcel", "target": Vector3(-15, 0, 15), "reward": 120, "requires_vehicle": false, "requires_on_foot": true},
				{"chapter": 2, "title": "NORTH SIDE DELIVERY", "detail": "Take the sealed parcel to the north avenue meeting point and find out who is watching the family.", "briefing": "MARCUS: Someone has been following my family. I will make this delivery, but I need answers about who sent them.", "completion": "CONTACT: This is bigger than a family argument. A crew has been leaning on the whole neighbourhood. Go home, but stay alert.", "interaction": "Tap INTERACT to hand over the parcel and ask who has been watching the family.", "prop_asset": "Dhaka_Story_Evidence_Case", "target": Vector3(0, 0, -96), "reward": 180, "requires_vehicle": true, "requires_on_foot": false},
				{"chapter": 3, "title": "HOME IS NOT SAFE", "detail": "Return to the family home and protect the people waiting there.", "briefing": "MARCUS: No more running errands for strangers. My family comes first. I am going home now.", "completion": "MARCUS: We are together tonight. Tomorrow I find out who brought trouble to our door. This is not over.", "interaction": "Tap INTERACT to check on the family and secure the house for the night.", "prop_asset": "Dhaka_Story_Evidence_Case", "target": home_position + Vector3(0, 0, -7.5), "reward": 250, "requires_vehicle": false, "requires_on_foot": true}
			]
		1:
			return [
				{"chapter": 1, "title": "RACER'S CALL", "detail": "Meet the underground racing contact at the central junction.", "briefing": "FELIX: One clean race could get me out of debt. I need to meet the organiser before the streets fill up.", "completion": "RACE ORGANISER: You have speed, but someone paid to make sure you lose. Find out who before the next run.", "interaction": "Tap INTERACT to meet the race organiser and hear the warning.", "prop_asset": "Dhaka_Story_Racing_Trophy", "target": Vector3(0, 0, 0), "reward": 140, "requires_vehicle": false, "requires_on_foot": true},
				{"chapter": 2, "title": "THE TEST RUN", "detail": "Reach the east avenue checkpoint and prove the car can handle the pressure.", "briefing": "FELIX: They think they can scare me off the road. I will make the east run and see who follows.", "completion": "FELIX: That was no random traffic. Someone is testing me. I need to lay low and think.", "interaction": "Tap INTERACT to finish the east avenue test run and record the result.", "prop_asset": "Dhaka_Story_Racing_Trophy", "target": Vector3(96, 0, 0), "reward": 220, "requires_vehicle": true, "requires_on_foot": false},
				{"chapter": 3, "title": "COOL DOWN", "detail": "Return to the city apartment and decide whether the racing crew can be trusted.", "briefing": "FELIX: Winning is not worth getting someone else hurt. I need to get home and make my own plan.", "completion": "FELIX: I am done being somebody else's pawn. The next race will be on my terms.", "interaction": "Tap INTERACT to return home and make your own racing plan.", "prop_asset": "Dhaka_Story_Racing_Trophy", "target": home_position + Vector3(0, 0, -7.5), "reward": 280, "requires_vehicle": false, "requires_on_foot": true}
			]
		_:
			return [
				{"chapter": 1, "title": "OLD DEBT", "detail": "Find the west-side contact who knows why an old debt has resurfaced.", "briefing": "DAMIAN: I left this life behind. If the debt has found me again, somebody knows where I live. Time to ask questions.", "completion": "WEST-SIDE CONTACT: The debt was bought, not inherited. A new player is collecting names across the river.", "interaction": "Tap INTERACT to confront the west-side contact about the old debt.", "prop_asset": "Dhaka_Story_Ledger", "target": Vector3(-96, 0, 0), "reward": 160, "requires_vehicle": false, "requires_on_foot": true},
				{"chapter": 2, "title": "QUIET PICKUP", "detail": "Reach the south avenue and recover the hidden ledger before it changes hands.", "briefing": "DAMIAN: The ledger can tell me who bought the debt. I need it before the courier reaches the market.", "completion": "DAMIAN: These names connect the racing crew and the people watching Marcus. This is one operation.", "interaction": "Tap INTERACT to recover the hidden ledger before the courier arrives.", "prop_asset": "Dhaka_Story_Ledger", "target": Vector3(0, 0, 96), "reward": 240, "requires_vehicle": true, "requires_on_foot": false},
				{"chapter": 3, "title": "SAFE HOUSE", "detail": "Return to the riverside house and secure the ledger for the next move.", "briefing": "DAMIAN: I have enough to expose the network, but not enough to finish it. First I secure the evidence.", "completion": "DAMIAN: The three of us are now tied to the same story. I will contact Marcus and Felix. The real fight starts next.", "interaction": "Tap INTERACT to secure the ledger inside the riverside safe house.", "prop_asset": "Dhaka_Story_Ledger", "target": home_position + Vector3(0, 0, -7.5), "reward": 320, "requires_vehicle": false, "requires_on_foot": true}
			]


static func validate_story_data() -> bool:
	var total := 0
	for character_index in range(3):
		var missions := get_missions(character_index, Vector3.ZERO)
		if missions.size() != 3:
			return false
		for mission in missions:
			total += 1
			if not mission.has("chapter") or not mission.has("title") or not mission.has("detail") or not mission.has("briefing") or not mission.has("completion") or not mission.has("target") or not mission.has("reward") or not mission.has("requires_vehicle") or not mission.has("requires_on_foot") or not mission.has("interaction") or not mission.has("prop_asset"):
				return false
			if bool(mission["requires_vehicle"]) == bool(mission["requires_on_foot"]):
				return false
			if String(mission["briefing"]).length() < 24 or String(mission["completion"]).length() < 24 or String(mission["interaction"]).length() < 30 or String(mission["prop_asset"]).length() < 12:
				return false
	var finale := get_shared_finale(Vector3.ZERO)
	if finale.size() != 1 or int(finale[0]["chapter"]) != 4 or String(finale[0]["briefing"]).length() < 40 or String(finale[0]["completion"]).length() < 40 or String(finale[0]["interaction"]).length() < 30 or String(finale[0]["prop_asset"]).length() < 12:
		return false
	return total == 9 and bool(finale[0]["requires_vehicle"]) and not bool(finale[0]["requires_on_foot"])


static func can_unlock_shared_finale(completed_arcs: Array[int]) -> bool:
	if completed_arcs.size() < 3:
		return false
	return completed_arcs[0] >= 3 and completed_arcs[1] >= 3 and completed_arcs[2] >= 3


static func get_shared_finale(home_position: Vector3) -> Array[Dictionary]:
	return [
		{"chapter": 4, "title": "THE RIVER CONVERGENCE", "detail": "Drive the recovered evidence to the river-port exchange and bring the three leads together.", "briefing": "MARCUS: The ledger connects every threat. FELIX: Then we end this together. DAMIAN: Keep the evidence safe. Tonight, the city gets its answer.", "completion": "MARCUS: The families are safe. FELIX: The crew can no longer control the streets. DAMIAN: We have exposed the network, but rebuilding trust will take time. Dhaka is ours again.", "interaction": "Tap INTERACT to hand over the evidence and bring all three story leads together.", "prop_asset": "Dhaka_Story_Evidence_Case", "target": Vector3(96, 0, 96), "reward": 600, "requires_vehicle": true, "requires_on_foot": false}
	]
