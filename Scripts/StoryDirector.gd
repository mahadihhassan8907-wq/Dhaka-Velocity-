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


static func get_bonus_missions(character_index: int, home_position: Vector3) -> Array[Dictionary]:
	var missions: Array[Dictionary] = []
	match character_index:
		0:
			missions = [
				_mission(7, "CROSSING WINDOW", "Beat the closing rail crossing and reach the riverside contact before the short window expires.", "MARCUS: The contact has one chance to move the evidence. Watch the crossing, choose the clear lane and do not waste time.", "MARCUS: We made the window. The contact is safe and the evidence is still clean.", "Reach both marked approach points, then meet the contact on foot.", Vector3(-44, 0, -84), 610, true),
				_mission(8, "BLOCK BY BLOCK", "Check two lookout corners and identify the tail car without hitting civilians or traffic.", "MARCUS: They are circling the block again. I need two clean sightings. No reckless driving this time.", "MARCUS: Two sightings, one plate. I know exactly which crew is watching us.", "Visit both lookout markers and stop at the final observation point.", Vector3(-132, 0, 24), 680, true),
				_mission(9, "SAFE EXIT", "Reach the family pickup point, switch to foot and escort the witness to the nearby safe door.", "MARCUS: The witness is close. Park clear, get them inside and keep the route short.", "MARCUS: The witness is safe. That is one less person they can threaten.", "Drive to the pickup, then leave the vehicle and reach the safe door.", Vector3(-96, 0, -120), 760, true)
			]
		1:
			missions = [
				_mission(7, "REDLINE TEST", "Hit three short sprint gates cleanly while keeping the car under control.", "FELIX: They want to see if I can drive fast without losing the car. Three gates, clean lines. No excuses.", "FELIX: Clean split times. They cannot call that luck.", "Pass the three sprint gates and stop inside the finish zone.", Vector3(144, 0, -48), 620, true),
				_mission(8, "GARAGE SWITCH", "Reach the garage, get out and retrieve the correct setup card before the mechanic closes.", "FELIX: The mechanic has the setup sheet. I need to get there, park properly and find the right card.", "FELIX: Got it. The setup proves the race was rigged.", "Drive to the garage, then finish the search on foot.", Vector3(72, 0, 120), 690, true),
				_mission(9, "RIVERPORT SPRINT", "Complete a compact riverport route and reach the timing booth before the rival crew.", "FELIX: One last short run. Take the tight route, keep the wheels planted and get the timing slip.", "FELIX: That is the fastest clean time. The crew has no excuse left.", "Clear the route gates and reach the timing booth.", Vector3(132, 0, 132), 780, true)
			]
		_:
			missions = [
				_mission(7, "DOCKSIDE TRACE", "Check two dock markers and identify the launch linked to the debt transfer.", "DAMIAN: The launch will not wait. Two checks, one registration. Keep this quick and quiet.", "DAMIAN: The number matches the ledger. We have the right launch.", "Visit both dock markers and inspect the final launch point.", Vector3(48, 0, 156), 630, true),
				_mission(8, "PAPER TRAIL", "Reach the warehouse office and recover the correct transfer record on foot.", "DAMIAN: The clerk is leaving. Get inside, find the matching transfer and do not waste the opening.", "DAMIAN: The payment trail is confirmed. The buyer cannot hide behind the front company now.", "Park outside and reach the warehouse office on foot.", Vector3(-144, 0, 72), 700, false),
				_mission(9, "QUIET HANDOFF", "Move the evidence through two short rendezvous points and finish at the central exchange.", "DAMIAN: Two handoffs, no detours. Keep the file with you and get it to the exchange.", "DAMIAN: The file is in safe hands. The three leads can move on the same information.", "Reach both rendezvous markers and complete the central handoff.", Vector3(36, 0, -132), 790, true)
			]
	for i in range(missions.size()):
		missions[i]["difficulty"] = "HARD"
		missions[i]["time_limit"] = 105.0 + float(i * 8)
		missions[i]["route_points"] = _bonus_route(character_index, i, missions[i]["target"])
	return missions


static func _bonus_route(character_index: int, mission_index: int, target: Vector3) -> Array[Vector3]:
	var offsets: Array[Vector3] = [
		Vector3(-18, 0, 12),
		Vector3(16, 0, -14)
	]
	var sign_value := -1.0 if (character_index + mission_index) % 2 == 0 else 1.0
	return [target + offsets[0] * sign_value, target + offsets[1] * sign_value, target]



static func get_major_operation_missions(character_index: int) -> Array[Dictionary]:
	var missions: Array[Dictionary] = []
	match character_index:
		0:
			missions = [
				_mission(10, "NIGHTFALL ESCAPE", "Get the family witness out of a compromised safe location, evade the search and reach the river-side extraction.", "MARCUS: The safe address is burned. Get the witness into the car, avoid the roadblocks and take the back streets to the extraction point.", "MARCUS: We got them out. The crew knows we are pushing back, and there is no going home to the old routine.", "Collect the witness at the marked door, clear the escape gates and reach the extraction zone.", Vector3(-248,0,208), 1050, true),
				_mission(11, "THE BIG SCORE: THE VAULT", "Reach the reserve bank vault, secure the high-value evidence and cash, then prepare the crew for the getaway.", "MARCUS: The vault is the target. Get inside, secure the reserve ledger and cash, then move the crew to the escape route.", "MARCUS: Everyone is in position. The operation is ready, but one mistake will bring the whole city down on us.", "Reach the reserve vault through the marked approach and interact at the vault door to secure the score.", Vector3(300,0,80), 1250, true),
				_mission(12, "THE LONG GETAWAY", "Drive the crew and evidence through a multi-district escape route and reach the final safe location.", "MARCUS: Keep the car moving, watch the roadblocks and do not abandon the evidence. We only get one clean exit.", "MARCUS: We made it. The crew is safe and the evidence can finally expose the people behind the operation.", "Clear every escape checkpoint and interact at the final safe location.", Vector3(250,0,260), 1450, true)
			]
		1:
			missions = [
				_mission(10, "REDLINE ESCAPE", "Break away from a rival crew after a race-day setup and reach the garage district without losing control.", "FELIX: They have blocked the main avenue. Use the side roads, keep the car stable and reach the garage before they close in.", "FELIX: I got away. They wanted the car and the timing data. Now I know the race was only the cover.", "Drive through the escape gates and reach the garage marker.", Vector3(260,0,-220), 1080, true),
				_mission(11, "THE BIG SCORE: THE VAULT", "Reach the reserve vault, secure the timing ledger and high-value cash, then get the crew ready to move.", "FELIX: We are at the vault. Keep the approach clean, secure the score and get ready to drive the crew out.", "FELIX: The timing is locked. The score is possible, but the exit has to be perfect.", "Clear the vault approach gates and interact at the reserve vault to secure the score.", Vector3(300,0,80), 1280, true),
				_mission(12, "THE BIG SCORE: GETAWAY", "Lead the getaway across the city and deliver the crew to the final safehouse.", "FELIX: The job is done. Now drive. Avoid the bottlenecks, keep the crew together and do not miss the safehouse turn.", "FELIX: We made the drop. That was the biggest run of my life, and we did it together.", "Clear the getaway route and interact at the safehouse.", Vector3(220,0,300), 1500, true)
			]
		_:
			missions = [
				_mission(10, "COLD EXIT", "Escape a compromised warehouse after recovering the transfer evidence and reach the riverside route.", "DAMIAN: The warehouse is compromised. Keep the evidence close, get out and take the riverside route before the exits close.", "DAMIAN: The evidence is intact. The people who bought the debt now know we have the full paper trail.", "Clear the warehouse escape markers and reach the riverside contact.", Vector3(-300,0,180), 1100, true),
				_mission(11, "THE BIG SCORE: VAULT CONTROL", "Reach the reserve vault control room, secure the transfer records and coordinate the crew's exit.", "DAMIAN: I will secure the transfer records from the vault control room. Keep the route clear and coordinate the exit.", "DAMIAN: The handoff is complete. The operation depends on the getaway staying clean.", "Reach the vault control room through the marked route and interact to secure the transfer records.", Vector3(160,0,280), 1300, true),
				_mission(12, "NO ONE LEFT BEHIND", "Recover a separated crew member and lead the final escape to the safehouse.", "DAMIAN: One of ours is still out there. We do not leave anyone behind. Find them, then take the full crew to safety.", "DAMIAN: Everyone made it. The operation is over, and the three of us can decide what comes next.", "Reach the recovery point, then clear the safehouse route.", Vector3(-220,0,300), 1480, true)
			]
	for i in range(missions.size()):
		var route_target: Vector3 = missions[i]["target"]
		missions[i]["difficulty"] = "HARD"
		missions[i]["time_limit"] = 190.0 + float(i * 25)
		missions[i]["route_points"] = [
			route_target + Vector3(-70,0,35),
			route_target + Vector3(-25,0,-65),
			route_target + Vector3(55,0,-35),
			route_target + Vector3(80,0,40),
			route_target
		]
	return missions

static func validate_story_data() -> bool:
	for character_index in range(3):
		var missions := get_missions(character_index, Vector3.ZERO)
		missions.append_array(get_bonus_missions(character_index, Vector3.ZERO))
		missions.append_array(get_major_operation_missions(character_index))
		if missions.size() != 12:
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
			if mission_index >= 9 and (float(mission.get("time_limit", 0.0)) <= 0.0 or (mission.get("route_points", []) as Array).size() < 3):
				return false
	var finale := get_shared_finale(Vector3.ZERO)
	return finale.size() == 1 and int(finale[0]["chapter"]) == 13 and bool(finale[0]["requires_vehicle"]) and not bool(finale[0]["requires_on_foot"])

static func can_unlock_shared_finale(completed_arcs: Array[int]) -> bool:
	if completed_arcs.size() < 3:
		return false
	return completed_arcs[0] >= 12 and completed_arcs[1] >= 12 and completed_arcs[2] >= 12

static func get_shared_finale(home_position: Vector3) -> Array[Dictionary]:
	return [
		_mission(13, "THE RIVER CONVERGENCE", "Drive the recovered evidence to the river-port exchange and bring the three leads together.", "MARCUS: The ledger connects every threat. FELIX: Then we end this together. DAMIAN: Keep the evidence safe. Tonight, the city gets its answer.", "MARCUS: The families are safe. FELIX: The crew can no longer control the streets. DAMIAN: We have exposed the network, but rebuilding trust will take time. Dhaka is ours again.", "Tap INTERACT to hand over the evidence and bring all three story leads together.", Vector3(96, 0, 96), 900, true)
	]
