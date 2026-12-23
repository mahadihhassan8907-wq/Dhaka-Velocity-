extends RefCounted
## Dhaka Velocity: three interwoven six-chapter protagonist arcs and a shared finale.

const ARC_NAMES: Array[String] = ["HOMEFRONT", "THE LAST LAP", "DEBTS OF THE RIVER"]

static func get_arc_name(character_index: int) -> String:
	return ARC_NAMES[clampi(character_index, 0, ARC_NAMES.size() - 1)]

static func _mission(chapter: int, title: String, detail: String, briefing: String, completion: String, interaction: String, target: Vector3, reward: int, vehicle: bool) -> Dictionary:
	return {"chapter": chapter, "title": title, "detail": detail, "briefing": briefing, "completion": completion, "interaction": interaction, "target": target, "reward": reward, "requires_vehicle": vehicle, "requires_on_foot": not vehicle}

static func get_missions(character_index: int, home_position: Vector3) -> Array[Dictionary]:
	match character_index:
		0:
			return [
				_mission(1, "A FAMILY FAVOUR", "Collect a sealed parcel from the neighbourhood shop before the evening rush.", "MARCUS: My sister called twice. Something is wrong at home. First, I need to collect the parcel she left at the corner shop.", "SHOPKEEPER: Your sister said not to trust the first person who asks about this parcel. Keep it close.", "Tap INTERACT to collect the sealed family parcel from the shopkeeper.", Vector3(-15, 0, 15), 120, false),
				_mission(2, "NORTH SIDE DELIVERY", "Take the sealed parcel to the north avenue meeting point and find out who is watching the family.", "MARCUS: Someone has been following my family. I will make this delivery, but I need answers about who sent them.", "CONTACT: This is bigger than a family argument. A crew has been leaning on the whole neighbourhood. Go home, but stay alert.", "Tap INTERACT to hand over the parcel and ask who has been watching the family.", Vector3(0, 0, -96), 180, true),
				_mission(3, "HOME IS NOT SAFE", "Return to the family home and protect the people waiting there.", "MARCUS: No more running errands for strangers. My family comes first. I am going home now.", "MARCUS: We are together tonight. Tomorrow I find out who brought trouble to our door. This is not over.", "Tap INTERACT to check on the family and secure the house for the night.", home_position + Vector3(0, 0, -7.5), 250, false),
				_mission(4, "A NAME IN THE LEDGER", "Meet a neighbourhood shop owner and compare the parcel markings with the recovered debt ledger.", "MARCUS: The parcel has a mark I have seen before. If it matches the ledger, someone close to home is feeding them information.", "SHOPKEEPER: The mark belongs to a shell company. Your family was not chosen at random.", "Tap INTERACT to compare the parcel seal with the ledger evidence.", Vector3(-72, 0, 42), 340, false),
				_mission(5, "NIGHT WATCH", "Drive to three neighbourhood lookout points and identify the vehicle circling the family block.", "MARCUS: I will not wait for another warning. I need to learn their route and make sure my family has a safe way out.", "MARCUS: Same vehicle, same route. They are watching the whole block. I have enough to turn the tables.", "Tap INTERACT at the final lookout to record the surveillance route.", Vector3(-128, 0, -44), 420, true),
				_mission(6, "SAFE PASSAGE", "Escort a family contact across the city to a secure meeting point.", "MARCUS: We have a witness who can connect the shell company to the crew. Get them across town without losing them.", "MARCUS: They made it safely. Now the evidence can reach the others. I am ready to finish this together.", "Tap INTERACT at the safe meeting point to complete the escort.", Vector3(112, 0, -84), 520, true)
			]
		1:
			return [
				_mission(1, "RACER'S CALL", "Meet the underground racing contact at the central junction.", "FELIX: One clean race could get me out of debt. I need to meet the organiser before the streets fill up.", "RACE ORGANISER: You have speed, but someone paid to make sure you lose. Find out who before the next run.", "Tap INTERACT to meet the race organiser and hear the warning.", Vector3(0, 0, 0), 140, false),
				_mission(2, "THE TEST RUN", "Reach the east avenue checkpoint and prove the car can handle the pressure.", "FELIX: They think they can scare me off the road. I will make the east run and see who follows.", "FELIX: That was no random traffic. Someone is testing me. I need to lay low and think.", "Tap INTERACT to finish the east avenue test run and record the result.", Vector3(96, 0, 0), 220, true),
				_mission(3, "COOL DOWN", "Return to the city apartment and decide whether the racing crew can be trusted.", "FELIX: Winning is not worth getting someone else hurt. I need to get home and make my own plan.", "FELIX: I am done being somebody else's pawn. The next race will be on my terms.", "Tap INTERACT to return home and make your own racing plan.", home_position + Vector3(0, 0, -7.5), 280, false),
				_mission(4, "UNDER THE LIGHTS", "Win a sanctioned night sprint and identify the crew member sabotaging the route.", "FELIX: I want a fair run. If someone is changing the route markers, I will catch them in the act.", "FELIX: The route was altered from the control van. I have the plate number and the organiser's name.", "Tap INTERACT at the finish area to submit the race evidence.", Vector3(138, 0, 32), 360, true),
				_mission(5, "THE GARAGE DEAL", "Meet a mechanic and recover the original setup sheet for the tampered race car.", "FELIX: The car was not just slowed down. Someone changed the setup. The mechanic can prove who paid for it.", "MECHANIC: I kept the original sheet. The payment came through the same shell company Marcus found.", "Tap INTERACT at the garage desk to recover the setup sheet.", Vector3(68, 0, 116), 430, false),
				_mission(6, "ONE LAST CLEAN LAP", "Complete the riverport circuit and deliver the timing record to the three-protagonist meeting.", "FELIX: One clean lap, no tricks. I want the timing record to show what happened and who tried to stop me.", "FELIX: The record is clean. The same network is behind the racing crew and the pressure on Marcus. Let's end it.", "Tap INTERACT at the riverport control point to submit the final timing record.", Vector3(144, 0, 144), 540, true)
			]
		_:
			return [
				_mission(1, "OLD DEBT", "Find the west-side contact who knows why an old debt has resurfaced.", "DAMIAN: I left this life behind. If the debt has found me again, somebody knows where I live. Time to ask questions.", "WEST-SIDE CONTACT: The debt was bought, not inherited. A new player is collecting names across the river.", "Tap INTERACT to confront the west-side contact about the old debt.", Vector3(-96, 0, 0), 160, false),
				_mission(2, "QUIET PICKUP", "Reach the south avenue and recover the hidden ledger before it changes hands.", "DAMIAN: The ledger can tell me who bought the debt. I need it before the courier reaches the market.", "DAMIAN: These names connect the racing crew and the people watching Marcus. This is one operation.", "Tap INTERACT to recover the hidden ledger before the courier arrives.", Vector3(0, 0, 96), 240, true),
				_mission(3, "SAFE HOUSE", "Return to the riverside house and secure the ledger for the next move.", "DAMIAN: I have enough to expose the network, but not enough to finish it. First I secure the evidence.", "DAMIAN: The three of us are now tied to the same story. I will contact Marcus and Felix. The real fight starts next.", "Tap INTERACT to secure the ledger inside the riverside safe house.", home_position + Vector3(0, 0, -7.5), 320, false),
				_mission(4, "THE BUYER'S TRAIL", "Follow the paper trail to a warehouse contact and identify who purchased the debt.", "DAMIAN: The ledger gives me a company, not a person. The warehouse clerk knows who signed the transfer.", "CLERK: The buyer used a courier firm with river access. The payment trail is still active.", "Tap INTERACT at the warehouse office to collect the transfer record.", Vector3(-144, 0, 72), 390, false),
				_mission(5, "RIVER CROSSING", "Take the recovered transfer record to a riverside informant before the trail goes cold.", "DAMIAN: The informant can verify the launch number. Keep the record safe and do not let the courier get ahead.", "DAMIAN: The launch is registered to a front company. That is the link we needed.", "Tap INTERACT at the riverside exchange to verify the launch record.", Vector3(48, 0, 156), 470, true),
				_mission(6, "THE EVIDENCE RUN", "Carry the verified evidence to the central safe location for the joint operation.", "DAMIAN: I have the buyer, the route and the payment. Now all three leads need to see the same evidence.", "DAMIAN: The file is secure. Marcus and Felix are ready. We can bring the network into the open.", "Tap INTERACT at the central evidence point to secure the verified file.", Vector3(36, 0, -132), 560, true)
			]

static func validate_story_data() -> bool:
	for character_index in range(3):
		var missions := get_missions(character_index, Vector3.ZERO)
		if missions.size() != 6:
			return false
		for mission_index in range(missions.size()):
			var mission: Dictionary = missions[mission_index]
			if int(mission.get("chapter", -1)) != mission_index + 1:
				return false
			for key in ["title", "detail", "briefing", "completion", "interaction", "target", "reward", "requires_vehicle", "requires_on_foot"]:
				if not mission.has(key):
					return false
			if bool(mission["requires_vehicle"]) == bool(mission["requires_on_foot"]):
				return false
			if String(mission["briefing"]).length() < 24 or String(mission["completion"]).length() < 24 or String(mission["interaction"]).length() < 30:
				return false
	var finale := get_shared_finale(Vector3.ZERO)
	return finale.size() == 1 and int(finale[0]["chapter"]) == 7 and bool(finale[0]["requires_vehicle"]) and not bool(finale[0]["requires_on_foot"])

static func can_unlock_shared_finale(completed_arcs: Array[int]) -> bool:
	if completed_arcs.size() < 3:
		return false
	return completed_arcs[0] >= 6 and completed_arcs[1] >= 6 and completed_arcs[2] >= 6

static func get_shared_finale(home_position: Vector3) -> Array[Dictionary]:
	return [
		_mission(7, "THE RIVER CONVERGENCE", "Drive the recovered evidence to the river-port exchange and bring the three leads together.", "MARCUS: The ledger connects every threat. FELIX: Then we end this together. DAMIAN: Keep the evidence safe. Tonight, the city gets its answer.", "MARCUS: The families are safe. FELIX: The crew can no longer control the streets. DAMIAN: We have exposed the network, but rebuilding trust will take time. Dhaka is ours again.", "Tap INTERACT to hand over the evidence and bring all three story leads together.", Vector3(96, 0, 96), 900, true)
	]
