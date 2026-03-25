model Stages

global {
	int actTime <- 500;
	int actStart <- 10;
	
	init {
		create Stage with: (location: {10, 10});
		create Stage with: (location: {60, 10});
		create Stage with: (location: {10, 60});		
		create Stage with: (location: {60, 60});
		create Guest number: 40;
	}
}

species Guest skills: [moving, fipa] {
	float lightShowPreference <- rnd(1.0);
	float speakerPreference <- rnd(1.0);
	float musicStylePreference <- rnd(1.0);
	float crowdPreference <- rnd(-2.0, 2.0);
	Stage stageToGo <- nil;
	Stage originalStage <- nil;
	map<Stage, float> baseUtilities <- [];
	string state <- "wandering";
	
	reflex wander when: stageToGo = nil {
		do wander amplitude: 90.0;
	}
		
	reflex goToStage when: stageToGo != nil {
		do goto(stageToGo);
	}
	
	reflex clearStage when: time = actStart + actTime {
		stageToGo <- nil;
	}
	
	reflex query when: time = actStart {
		state <- "waiting_stages";
		do start_conversation to: list(Stage) protocol: 'no-protocol' performative: 'query' contents: [];
	}
	
	reflex choosePreferredAct when: state = "waiting_stages" and (!empty(informs)) {
		Stage maxStage <- nil;
		float maxUtility <- 0.0;
		loop inf over: informs {
			float lightShow <- inf.contents[0] as float;
			float speaker <- inf.contents[1] as float;
			float musicStyle <- inf.contents[2] as float;
			float utility <- calculate_utility(lightShow, speaker, musicStyle);
			baseUtilities[inf.sender] <- utility; 
			if (utility > maxUtility) {
				maxUtility <- utility;
				maxStage <- inf.sender;
			}
		}
		originalStage <- maxStage;
		state <- "waiting_leader";
		do start_conversation to: [list(Guest)[0]] protocol: 'no-protocol' performative: 'query' contents: [maxStage, baseUtilities, crowdPreference];
	}
	
	reflex getActFromLeader when: state = "waiting_leader" and (!empty(informs)) {
		loop inf over: informs {
			Stage st <- inf.contents[0] as Stage;
			write name + ": Going to: " + st + ", Original Stage: " + originalStage;
			stageToGo <- st;
			state <- "wandering";
		}
	}
	
	reflex  when: (!empty(queries)) {
		map<Stage, int> attendants;
		map<Guest, pair<Stage, float>> distribution;
		list<message> msg;
		float globalUtility <- 0.0;
		loop q over: queries {
			Stage st <- q.contents[0] as Stage;
			int attend <- attendants[st];
			int newAttend <- attend = nil ? 1 : attend + 1;
			attendants[st] <- newAttend;
			add q to: msg;
		}
		loop q over: msg {
			Stage st <- q.contents[0] as Stage;
			Guest g <- q.sender as Guest;
			map<Stage, float> bUtils <- q.contents[1] as map<Stage, float>;
			float utility <- bUtils[st];
			float crwdPrfrc <- q.contents[2] as float;
			float utilityWithCrowdPreference <- calculate_crowd_mass_utility(utility, crwdPrfrc, attendants[st]);
			pair<Stage, float> utilityForStage <- pair(st, utilityWithCrowdPreference);
			distribution[g] <- utilityForStage;
			globalUtility <- globalUtility + utilityWithCrowdPreference;
		}
		loop p over: msg {
			Guest gP <- p.sender as Guest;
			Stage stP <- distribution[gP].key;
			float crwdPrfrcP <- p.contents[2] as float;
			map<Stage, float> baseUtilitiesP <- p.contents[1] as map<Stage, float>;
			loop q over: msg {
				Guest gQ <- q.sender as Guest;
				Stage stQ <- distribution[gQ].key;
				if (gP = gQ or stP = stQ) {
					continue;
				}
				float crwdPrfrcQ <- q.contents[2] as float;
				map<Stage, float> baseUtilitiesQ <- q.contents[1] as map<Stage, float>;
				float utilPP <- distribution[gP][stP];
				float utilQQ <- distribution[gQ][stQ];
				float totalBaseUtil <- utilPP + utilQQ;
				float utilPQ <- calculate_crowd_mass_utility(baseUtilitiesP[stQ], crwdPrfrcP, attendants[stQ]);
				float utilQP <- calculate_crowd_mass_utility(baseUtilitiesQ[stP], crwdPrfrcQ, attendants[stP]);
				if ((utilPQ + utilQP) > totalBaseUtil) {
					write "Swapping: " + gP + " and " + gQ + " stages!";
					write "Previous Global Utility: " + globalUtility;
					globalUtility <- globalUtility - (utilPP + utilQQ) + (utilPQ + utilQP);
					write "New Global Utility: " + globalUtility;
					distribution[gP] <- pair(stQ, utilPQ);
					distribution[gQ] <- pair(stP, utilQP);
				}
			}
		}
		loop p over: msg {
			Guest g <- p.sender;
			Stage st <- distribution[g].key;
			do inform message: p contents: [st];
		}
	}

	
	float calculate_utility (float lightShow, float speaker, float musicStyle) {
		return (lightShowPreference * lightShow) + (speakerPreference * speaker) + (musicStylePreference * musicStyle);
	}
	
	float calculate_crowd_mass_utility (float baseUtility, float crwdPrfrc, int numberOfPeople) {
		return baseUtility + (crwdPrfrc * numberOfPeople);
	}
	
	aspect default {
		rgb stateColor <- rgb("black");
        draw circle(1) color:stateColor;
	}
}

species Stage skills: [fipa] {
	float lightShow <- rnd(1.0);
	float speaker <- rnd(1.0);
	float musicStyle <- rnd(1.0);
	
	reflex printValues when: time = 1 {
		write name + ": LightShow = " + lightShow + ", Speaker = " + speaker + ", MusicStyle = " + musicStyle;
	}
	
	reflex respond when: (!empty(queries)) {
		loop q over: queries {
			string dummy <- q.contents;
			do inform message: q contents: [lightShow, speaker, musicStyle];
		}
	}
	
	aspect default {
        draw square(5) color: #blue;
	}
}

experiment Festival type: gui {	
    output {
        display Festival {
	        species Guest aspect:default;  
			species Stage aspect:default;
        }
    }
}