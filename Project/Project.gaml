/**
* Name: FestivalBDI
* Based on the internal empty template. 
* Author: bakalis
* Tags: 
*/


model FestivalBDI

global {
	string bar <- "bar";
	string hike <- "hike";
	string house_party <- "house_party";
	string quiet <- "quiet";
	string easygoing <- "easygoing";
	string athletic <- "athletic";
	string drinker <- "drinker";
	string activities <- "activities";
	list<string> events <- [bar, hike, house_party];
	map<string, agent> events_to_places;
	map<string, float> happiness_per_type;
	bool neverSkip <- false;
	
	float totalHappiness <- 0.0;
	
	predicate nothing_to_do <- new_predicate("nothing_to_do");
	predicate choose_event <- new_predicate("choose_event");
	predicate move_to_event <- new_predicate("move_to_event");
	
	predicate event_chosen <- new_predicate("event_chosen");
	predicate at_event <- new_predicate("at_event");
	predicate interact_with_someone <- new_predicate("interact_with_someone");
	
	init {
		create QuietGuest number: 10;
		create AthleticGuest number: 10;
		create DrinkerGuest number: 10;
		create EasyGoingGuest number: 10;
		create ActivitiesGuest number: 10;
		create Bar with: (location: {10, 10});
		create Forest with: (location: {80, 10});
		create House with: (location: {10, 80});
		events_to_places[bar] <- list(Bar)[0];
		events_to_places[hike] <- list(Forest)[0];
		events_to_places[house_party] <- list(House)[0];
		happiness_per_type[quiet] <- 0.0;
		happiness_per_type[easygoing] <- 0.0;
		happiness_per_type[athletic] <- 0.0;
		happiness_per_type[drinker] <- 0.0;
		happiness_per_type[activities] <- 0.0;
	}
}

species Guest skills:[moving, fipa] control: simple_bdi {
	float physical_condition <- rnd(1.0);
	float financial_situation <- rnd(1.0);
	float mood;
	string participating_event <- nil;
	
	init {
		do add_desire(nothing_to_do);
	}
	
	rule belief: event_chosen new_desire: move_to_event strength: 3.0;
	rule belief: at_event new_desire: interact_with_someone strength: 3.0;
	
	plan wandering intention: nothing_to_do {
		do wander;
		if ((time as int) mod 100 = 0) {
			do remove_intention(nothing_to_do, true);
			do add_desire(choose_event);
		}
	}
	
	plan moving_to_event intention: move_to_event when: participating_event != nil {
		do goto(events_to_places[participating_event]);
		if (location = events_to_places[participating_event].location) {
			do remove_intention(move_to_event, true);
			do add_belief(at_event);
		}
	}
	
	plan communicate intention: interact_with_someone {
		loop times: 2 {
			Guest interacting <- (1 among (agents of_generic_species Guest where (each.participating_event = participating_event)))[0];
    		bool engage <- social_interaction(interacting);
    		if (engage) {
				do start_conversation to: [interacting] protocol: 'fipa-request' performative: 'inform' contents: [];
    		}
		}
		participating_event <- nil;
		do remove_intention(interact_with_someone, true);
		do remove_belief(at_event);
		do remove_belief(event_chosen);
		do add_desire(nothing_to_do);
	}
	
	reflex handleFipaMessages when: !empty(informs) {
		loop inf over: informs {
			Guest g <- inf.sender;
			do social_interaction(g);
			string c <- inf.contents;
		}
		participating_event <- nil;
		do remove_intention(interact_with_someone, true);
		do remove_belief(at_event);
		do remove_belief(event_chosen);
		do add_desire(nothing_to_do);
	}
	
	bool social_interaction(Guest guest) virtual: true;
	
}

species QuietGuest parent: Guest {
	int numberOfSkippedEvents <- 0;
	bool joinedAnEvent <- false;
	
	plan chooseEvent intention: choose_event {
		bool skippingEvent <- true;
		
		if (neverSkip) {
			skippingEvent <- false;
		} else {
			if (joinedAnEvent or numberOfSkippedEvents < 2) {
				joinedAnEvent <- false;
			} else {
				skippingEvent <- flip(0.1);
			}
		}
		
		if (skippingEvent) {
			write "Quiet Guest Skipping event: " + time;
			numberOfSkippedEvents <- numberOfSkippedEvents + 1;
			do remove_intention(choose_event, true);
			do add_desire(nothing_to_do);
		} else {
			string event <- (1 among events)[0];
			participating_event <- event;
			joinedAnEvent <- true;
			do remove_intention(choose_event, true);
			do add_belief(event_chosen);
		}
	}
	
	bool social_interaction(Guest guest) {
		mood <- rnd(1.0);
		float happinessChange <- 0.0;
		switch species(guest) {
			match QuietGuest {
				switch participating_event {
					match bar {
						write "2 Quiet people at a bar! What are we even doing here? I guess at least we don't bother one another!";
						happinessChange <- 0.1;
					}
					match hike {
						write "2 Quiet people at a forest! Why did we leave our house?! We need to work out at some point I guess :) Nature is good also";
						happinessChange <- 0.2;
					}
					match house_party {
						write "2 Quiet people at a house party! In our natural habitat for a change";
						happinessChange <- 0.5;
					}
				}
			}
			match EasyGoingGuest {
				switch participating_event {
					match bar {
						write "What a nice guy!";
						happinessChange <- 0.08;
					}
					match hike {
						write "Enjoying nature with an easygoing guy. Not bad at all";
						happinessChange <- 0.15;
					}
					match house_party {
						write "There is actually a person talking to me! He is not bad though!";
						happinessChange <- 0.2;
					}
				}
			}
			match AthleticGuest {
				switch participating_event {
					match bar {
						write "What is this guy doing here? All he talks about is how much he benches!";
						happinessChange <- 0.0;
					}
					match hike {
						if (physical_condition < 0.5) {
							write "No way I'm joining this crazy dude running like a crazy man in the forest!";
							return false;
						}
						write "This guy is running in the forest. It's hard to even keep up!!";
						happinessChange <- 0.0;
					}
					match house_party {
						write "This dude is only talking about the gym. At least we are in a house and not running or whatever";
						happinessChange <- 0.05;
					}
				}
			}
			match DrinkerGuest {
				switch participating_event {
					match bar {
						if (financial_situation < 0.5) {
							write "I can't afford all those drinks this guy wants to do! Passing!";
							return false;
						}
						write "I am getting super smaaaaaashed!!! :/";
						happinessChange <- -0.2;
					}
					match hike {
						write "What are we doing here? This guy doesn't seem like he's been out in the wild ever";
						happinessChange <- -0.2;
					}
					match house_party {
						write "All this guy does is chug drinks all night! At least he doesn't talk that much!";
						happinessChange <- 0.0;
					}
				}
			}
			match ActivitiesGuest {
				switch participating_event {
					match bar {
						write "This guy proposed ten different drinking games in half an hour! How does he even think of those things";
						happinessChange <- -0.05;
					}
					match hike {
						write "Not only have we walked 10km into a forest, this guy wants to play hide and seek as well! Wow";
						happinessChange <- -0.05;
					}
					match house_party {
						if (mood < 0.5) {
							write "I'm not quite in the mood to do all those things! Leave me alone";
							return false;
						}
						write "Playing all those board games isn't that bad!";
						happinessChange <- 0.2;
					}
				}
			}
		}
   		totalHappiness <- totalHappiness + happinessChange;
   		happiness_per_type[quiet] <- happiness_per_type[quiet] + happinessChange;
   		return true;
	}
	
	aspect standard_aspect {
        draw circle(1) color:rgb("pink");
    }
	
}

species EasyGoingGuest parent: Guest {
	
	plan chooseEvent intention: choose_event {
		string event <- (1 among events)[0];
		participating_event <- event;
		do remove_intention(choose_event, true);
		do add_belief(event_chosen);
	}
	
	bool social_interaction(Guest guest) {
		mood <- rnd(1.0);
        float happinessChange <- 0.0;
	    switch species(guest) {
	        match QuietGuest {
	            switch participating_event {
	                match bar {
	                    write "Quiet guys are chill. We can enjoy the vibe without too much chatter!";
	                    happinessChange <- 0.1;
	                }
	                match hike {
	                    write "Hiking with a quiet guy is peaceful. Nature speaks louder than words!";
	                    happinessChange <- 0.15;
	                }
	                match house_party {
	                    write "This quiet guy isn't saying much, but that's okay. I can keep the conversation light.";
	                    happinessChange <- 0.2;
	                }
	            }
	        }
	        match EasyGoingGuest {
	            switch participating_event {
	                match bar {
	                    write "Two easygoing guys at a bar? This is just too smooth! Cheers to good vibes.";
	                    happinessChange <- 0.3;
	                }
	                match hike {
	                    write "Hiking with another easygoing guy? No rush, no fuss. Just enjoying the trail!";
	                    happinessChange <- 0.25;
	                }
	                match house_party {
	                    write "A house party with a fellow easygoing person? Everything just flows perfectly.";
	                    happinessChange <- 0.4;
	                }
	            }
	        }
	        match AthleticGuest {
	            switch participating_event {
	                match bar {
	                    write "An athletic guy at the bar? I guess even gym bros need to unwind!";
	                    happinessChange <- 0.2;
	                }
	                match hike {
	                    write "Hiking with an athletic guy is refreshing. He keeps the pace up, but it's all good!";
	                    happinessChange <- 0.15;
	                }
	                match house_party {
	                    write "This athletic guy can't stop talking about fitness, but he's cool about it. No pressure!";
	                    happinessChange <- 0.1;
	                }
	            }
	        }
	        match DrinkerGuest {
	            switch participating_event {
	                match bar {
	                    write "This drinker is going all out! I'm just here to have a good time, but I’ll keep it balanced.";
	                    happinessChange <- 0.05;
	                }
	                match hike {
	                    write "Hiking with a drinker is a bit unusual, but hey, everyone has their style!";
	                    happinessChange <- 0.0;
	                }
	                match house_party {
	                    write "This drinker keeps the energy high. A bit much, but not bad overall.";
	                    happinessChange <- 0.1;
	                }
	            }
	        }
	        match ActivitiesGuest {
	            switch participating_event {
	                match bar {
	                    write "This activities guy is hyped even at a bar! His enthusiasm is contagious.";
	                    happinessChange <- 0.2;
	                }
	                match hike {
	                    write "Hiking with an activities guy means turning it into an adventure. I'm cool with that!";
	                    happinessChange <- 0.25;
	                }
	                match house_party {
	                    write "This guy is organizing games and challenges at the house party. Keeps things lively!";
	                    happinessChange <- 0.3;
	                }
	            }
	        }
	    }
	   	totalHappiness <- totalHappiness + happinessChange;
   		happiness_per_type[easygoing] <- happiness_per_type[easygoing] + happinessChange;
   		return true;
	}
	
	aspect standard_aspect {
        draw circle(1) color:rgb("orange");
    }
}

species AthleticGuest parent: Guest {
	bool joinedANonHikeEvent <- false;
	
	plan chooseEvent intention: choose_event {
		string event <- joinedANonHikeEvent ? hike : (1 among events)[0];
		joinedANonHikeEvent <- event != hike;
		participating_event <- event;
		do remove_intention(choose_event, true);
		do add_belief(event_chosen);
	}
	
	bool social_interaction(Guest guest) {
		mood <- rnd(1.0);
        float happinessChange <- 0.0;
	    switch species(guest) {
	        match QuietGuest {
	            switch participating_event {
	                match bar {
	                    write "A quiet guy at the bar? Not much to talk about, but I guess we both needed a break.";
	                    happinessChange <- 0.05;
	                }
	                match hike {
	                    write "Hiking with a quiet guy is fine. At least I can focus on my pace.";
	                    happinessChange <- 0.1;
	                }
	                match house_party {
	                    write "This quiet guy is sitting in the corner. I don't mind, but house parties need more energy!";
	                    happinessChange <- 0.0;
	                }
	            }
	        }
	        match EasyGoingGuest {
	            switch participating_event {
	                match bar {
	                    write "An easygoing guy at the bar? Chill vibes. Sometimes you need to relax after a workout.";
	                    happinessChange <- 0.1;
	                }
	                match hike {
	                    write "Hiking with an easygoing guy is refreshing. He keeps it simple and steady!";
	                    happinessChange <- 0.2;
	                }
	                match house_party {
	                    write "This easygoing guy is cool to hang with, but I’d rather be in the gym!";
	                    happinessChange <- 0.1;
	                }
	            }
	        }
	        match AthleticGuest {
	            switch participating_event {
	                match bar {
	                    write "Two athletic guys at a bar? We’re just talking protein shakes and workout routines. Perfect!";
	                    happinessChange <- 0.3;
	                }
	                match hike {
	                    write "Hiking with another athletic guy is awesome! We pushed each other to the limit!";
	                    happinessChange <- 0.4;
	                }
	                match house_party {
	                    write "Two athletic guys at a house party? We’ll probably end up challenging each other to push-ups!";
	                    happinessChange <- 0.3;
	                }
	            }
	        }
	        match DrinkerGuest {
	            switch participating_event {
	                match bar {
	                	if (financial_situation < 0.5) {
							write "I don't like drinking and I don't wanna spend any money! pass";
							return false;
						}
	                    write "A drinker at the bar? Not my scene. I’d rather be hydrating with water.";
	                    happinessChange <- -0.1;
	                }
	                match hike {
	                    write "Hiking with a drinker is frustrating. I need a real workout partner, not someone lagging behind.";
	                    happinessChange <- -0.2;
	                }
	                match house_party {
	                    write "This drinker is going wild. Not really my vibe, but I’ll keep it low-key.";
	                    happinessChange <- -0.05;
	                }
	            }
	        }
	        match ActivitiesGuest {
	            switch participating_event {
	                match bar {
	                    write "An activities guy at the bar? His energy is great, but I’d rather stick to fitness talk.";
	                    happinessChange <- 0.05;
	                }
	                match hike {
	                    write "Hiking with an activities guy is fun! We turned it into a competitive race. Loved it!";
	                    happinessChange <- 0.3;
	                }
	                match house_party {
						if (mood < 0.5) {
							write "Come on... Not today";
							return false;
						}
	                    write "This activities guy is all over the place. I prefer structure, but he keeps things lively.";
	                    happinessChange <- 0.2;
	                }
	            }
	        }
	    }
   		totalHappiness <- totalHappiness + happinessChange;
   		happiness_per_type[athletic] <- happiness_per_type[athletic] + happinessChange;
   		return true;
	}
	
	aspect standard_aspect {
        draw circle(1) color:rgb("magenta");
    }
}

species DrinkerGuest parent: Guest {
	bool joinedANonDrinkingEvent <- false;
	
	
	plan chooseEvent intention: choose_event {
		string event <- joinedANonDrinkingEvent ? (1 among [bar, house_party])[0] : (1 among events)[0];
		joinedANonDrinkingEvent <- event != bar and event != house_party;
		participating_event <- event;
		do remove_intention(choose_event, true);
		do add_belief(event_chosen);
	}
	
	bool social_interaction(Guest guest) {
		mood <- rnd(1.0);
        float happinessChange <- 0.0;
	    switch species(guest) {
	        match QuietGuest {
	            switch participating_event {
	                match bar {
	                    write "A quiet guy at the bar? Not much of a drinking buddy, but at least he's not killing the vibe.";
	                    happinessChange <- 0.05;
	                }
	                match hike {
	                    write "Hiking with a quiet guy? This is not my thing, and I think he's just as confused as I am!";
	                    happinessChange <- -0.2;
	                }
	                match house_party {
	                    write "This quiet guy is keeping to himself. That's fine, more drinks for me!";
	                    happinessChange <- 0.0;
	                }
	            }
	        }
	        match EasyGoingGuest {
	            switch participating_event {
	                match bar {
	                    write "An easygoing guy at the bar? The perfect drinking companion. Cheers, buddy!";
	                    happinessChange <- 0.2;
	                }
	                match hike {
	                    write "Hiking with an easygoing guy? At least he's not judging me for bringing a flask!";
	                    happinessChange <- 0.05;
	                }
	                match house_party {
	                    write "This easygoing guy is cool to party with. No drama, just fun!";
	                    happinessChange <- 0.3;
	                }
	            }
	        }
	        match AthleticGuest {
	            switch participating_event {
	                match bar {
	                    write "An athletic guy at the bar? He keeps talking about macros and calories, but hey, a drink's a drink!";
	                    happinessChange <- 0.2;
	                }
	                match hike {
						if (physical_condition < 0.5) {
							write "I'm in no condition to run with this guy! I'd rather go do shots!";
							return false;
						}
	                    write "Hiking with an athletic guy? Why am I even here? He's way too serious about this!";
	                    happinessChange <- -0.2;
	                }
	                match house_party {
	                    write "This athletic guy isn't drinking much, but he's chill enough to hang out with.";
	                    happinessChange <- 0.1;
	                }
	            }
	        }
	        match DrinkerGuest {
	            switch participating_event {
	                match bar {
	                    write "Two drinkers at the bar? This is where the real fun starts. Let's get another round!";
	                    happinessChange <- 0.5;
	                }
	                match hike {
	                    write "Hiking with another drinker? Why are we even here? Let’s turn back and hit the pub.";
	                    happinessChange <- -0.1;
	                }
	                match house_party {
	                    write "Two drinkers at a house party? We're the life of the party, no doubt about it!";
	                    happinessChange <- 0.4;
	                }
	            }
	        }
	        match ActivitiesGuest {
	            switch participating_event {
	                match bar {
	                    write "This activities guy keeps suggesting drinking games. I like his style!";
	                    happinessChange <- 0.3;
	                }
	                match hike {
	                    write "Hiking with an activities guy? He's got too much energy for this. Just let me sip my drink!";
	                    happinessChange <- -0.1;
	                }
	                match house_party {
						if (mood < 0.5) {
							write "Can't a man drink his booze without being annoyed so much??? .......";
							return false;
						}
	                    write "This activities guy is organizing games at the house party. Keeps things fun and fresh!";
	                    happinessChange <- 0.3;
	                }
	            }
	        }
	    }
	   	totalHappiness <- totalHappiness + happinessChange;
   		happiness_per_type[drinker] <- happiness_per_type[drinker] + happinessChange;
   		return true;
	}
	
	aspect standard_aspect {
        draw circle(1) color:rgb("purple");
    }
	
}

species ActivitiesGuest parent: Guest {
	
	plan chooseEvent intention: choose_event {
		string event <- (1 among events)[0];
		participating_event <- event;
		do remove_intention(choose_event, true);
		do add_belief(event_chosen);
	}
	
	
	bool social_interaction(Guest guest) {
   		mood <- rnd(1.0);
        float happinessChange <- 0.0;
	    switch species(guest) {
	        match QuietGuest {
	            switch participating_event {
	                match bar {
	                    write "A quiet guy at the bar? He's not into my drinking games, but at least he's not a buzzkill.";
	                    happinessChange <- 0.0;
	                }
	                match hike {
	                    write "Hiking with a quiet guy is tough. He doesn’t want to join in my hide-and-seek idea!";
	                    happinessChange <- -0.05;
	                }
	                match house_party {
	                    write "This quiet guy is sitting out most of the games, but that’s fine. The rest of us are having fun!";
	                    happinessChange <- 0.1;
	                }
	            }
	        }
	        match EasyGoingGuest {
	            switch participating_event {
	                match bar {
	                    write "An easygoing guy at the bar? He’s up for anything! My kind of teammate for drinking games.";
	                    happinessChange <- 0.2;
	                }
	                match hike {
	                    write "Hiking with an easygoing guy is awesome. He’s happy to try out my scavenger hunt idea!";
	                    happinessChange <- 0.3;
	                }
	                match house_party {
	                    write "This easygoing guy is the perfect partner for party games. We’re dominating the competition!";
	                    happinessChange <- 0.4;
	                }
	            }
	        }
	        match AthleticGuest {
	            switch participating_event {
	                match bar {
	                    write "An athletic guy at the bar? He’s a bit too serious, but I got him to play one round of darts!";
	                    happinessChange <- 0.1;
	                }
	                match hike {
						if (physical_condition < 0.5) {
							write "All I wanted was to play hide and seek! Not explore the whole forest!! Pass";
							return false;
						}
	                    write "Hiking with an athletic guy? He’s competitive, which makes my challenges even better!";
	                    happinessChange <- 0.4;
	                }
	                match house_party {
	                    write "This athletic guy prefers physical challenges, but he’s into the games once they get active!";
	                    happinessChange <- 0.3;
	                }
	            }
	        }
	        match DrinkerGuest {
	            switch participating_event {
	                match bar {
	                	if (financial_situation < 0.5) {
							write "Guy doesn't wanna play darts and monopoly. I don't wanna drink. so I'm out";
							return false;
						}
	                    write "A drinker at the bar? He’s loving all the drinking games I’m throwing out!";
	                    happinessChange <- 0.4;
	                }
	                match hike {
	                    write "Hiking with a drinker is tricky. He’s not really into the games!";
	                    happinessChange <- -0.1;
	                }
	                match house_party {
	                    write "This drinker keeps the energy high. He’s game for anything as long as drinks are involved!";
	                    happinessChange <- 0.3;
	                }
	            }
	        }
	        match ActivitiesGuest {
	            switch participating_event {
	                match bar {
	                    write "Two activities guys at the bar? It’s a non-stop stream of games and challenges. Everyone’s joining in!";
	                    happinessChange <- 0.5;
	                }
	                match hike {
	                    write "Hiking with another activities guy is the best. We’re coming up with challenges at every turn!";
	                    happinessChange <- 0.5;
	                }
	                match house_party {
	                    write "Two activities guys at a house party? This is the ultimate game night. Nobody’s bored here!";
	                    happinessChange <- 0.5;
	                }
	            }
	        }
	    }
	   	totalHappiness <- totalHappiness + happinessChange;
   		happiness_per_type[activities] <- happiness_per_type[activities] + happinessChange;
   		return true;
	}
	
	aspect standard_aspect {
        draw circle(1) color:rgb("teal");
    }
}

species Bar {
	aspect standard_aspect {
        draw square(5) color:rgb("red");
    }
}

species Forest {
	aspect standard_aspect {
        draw square(20) color:rgb("green");
    }
}

species House {
	
	aspect standard_aspect {
        draw square(4) color:rgb("blue");
    }
}

experiment Festival type: gui {
	parameter "Quiet Guy Never to Skip Events" var: neverSkip;
	
	output {
        display Festival {
            species House aspect:standard_aspect;
	        species Forest aspect:standard_aspect;   
	        species Bar aspect:standard_aspect;
	        species QuietGuest aspect:standard_aspect;
	        species EasyGoingGuest aspect:standard_aspect;
	        species AthleticGuest aspect:standard_aspect;
	        species DrinkerGuest aspect:standard_aspect;
	        species ActivitiesGuest aspect:standard_aspect;
        }
        display TotalHappiness {
        	chart "total happiness" type: series {
				data "total happiness" value: totalHappiness color: #blue;
			}
        }
        display HappinessPerType {
        	chart "Happiness Per Type" type: series {
				data "Quiet" value: happiness_per_type[quiet] color: #pink;
				data "Easygoing" value: happiness_per_type[easygoing] color: #orange;
				data "Athletic" value: happiness_per_type[athletic] color: #magenta;
				data "Drinker" value: happiness_per_type[drinker] color: #purple;
				data "Activities" value: happiness_per_type[activities] color: #teal;
				
			}
        }
    }
}
