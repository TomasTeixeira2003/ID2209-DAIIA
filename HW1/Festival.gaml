model Festival

global {
	int rangeForInformationCenter <- 20;
	int maxThirst <- 100;
	int maxHunger <- 200;
	int n_guests_init <- 10;
	bool enable_memory <- true;
	bool enable_security_guard <- false;
	int print_distance_after_cycles <- 10000;

	init {
		create Store with: (type:"food", location: {10, 10});
		create Store with: (type:"food", location: {60, 10});
		create Store with: (type:"drink", location: {10, 60});		
		create Store with: (type:"drink", location: {60, 60});
		create Guest number: n_guests_init;
		create InformationCenter with:(location: {100, 40});
		if (enable_security_guard) {
			create SecurityGuard;
		}
	}
}

species Guest skills: [moving] {
	int thirst <- maxThirst min:0 update: thirst-1;
	int hunger <- maxHunger min:0 update: hunger-1;
	list<point> drinkStores <- [];
	list<point> foodStores <- [];
	float total_distance <- 0.0;
	point previous_position <- location;
	int goToClosestStore <- 0;
	point visitingStore <- nil;
	int numberOfCycles <- 0;
	
	reflex move {
		do wander amplitude: 90.0;
		total_distance <- total_distance + (location distance_to previous_position);
		previous_position <- location;
		if (numberOfCycles = print_distance_after_cycles) {
			write "Total Distance after: " + print_distance_after_cycles + " is: " + total_distance;
		}
		numberOfCycles <- numberOfCycles + 1;
	}
	
	reflex replenishHunger when: hunger = 0 and (self.location distance_to ((Store where (each.type = "food")) closest_to (self.location))) < 1 {
		hunger <- maxHunger;
		if (!(foodStores contains visitingStore)) {
			add visitingStore to: foodStores;
		}
		goToClosestStore <- 0;
		visitingStore <- nil;
	}
	
	reflex replenishThirst when: thirst = 0 and (self.location distance_to ((Store where (each.type = "drink")) closest_to (self.location))) < 1 {
		thirst <- maxThirst;
		if (!(drinkStores contains visitingStore)) {
			add visitingStore to: drinkStores;
		}
		goToClosestStore <- 0;
		visitingStore <- nil;
	}
	
	reflex findFoodStore when: hunger = 0 and thirst != 0 {
		if (goToClosestStore = 0) {
			goToClosestStore <- flip(0.5) ? 1 : -1;
		}
		if (enable_memory = true and goToClosestStore = 1 and (!empty(foodStores))) {
			do goto(foodStores closest_to location);
		} else {
			if ((self.location distance_to (InformationCenter closest_to (self)).location) > rangeForInformationCenter and visitingStore = nil) {
				do goto(InformationCenter closest_to (self).location);
			} else if (visitingStore = nil) {
				ask InformationCenter {
					list<point> stores <- askForStores("food", myself);
					if (myself.goToClosestStore = 1) {
						 myself.visitingStore <- stores closest_to myself.location;
					} else {
						list<point> storesIhaveNotVisited <- stores where !(myself.foodStores contains each);
						myself.visitingStore <- empty(storesIhaveNotVisited) 
							? stores closest_to myself.location 
							: storesIhaveNotVisited closest_to myself.location;
					}					
				}
				do goto(visitingStore);
			} else {
				do goto(visitingStore);
			}	
		}	
	}
	
	reflex findWaterStore when: thirst = 0  {
		if (goToClosestStore = 0) {
			goToClosestStore <- flip(0.5) ? 1 : -1;
		}
		if (enable_memory = true and goToClosestStore = 1 and (!empty(drinkStores))) {
			do goto(drinkStores closest_to location);
		} else {
			if ((self.location distance_to (InformationCenter closest_to (self)).location) > rangeForInformationCenter and visitingStore = nil) {
				do goto(InformationCenter closest_to (self).location);
			} else if (visitingStore = nil) {
				ask InformationCenter {
					list<point> stores <- askForStores("drink", myself);
					if (myself.goToClosestStore = 1) {
						 myself.visitingStore <- stores closest_to myself.location;
					} else {
						list<point> storesIhaveNotVisited <- stores where !(myself.drinkStores contains each);
						myself.visitingStore <- empty(storesIhaveNotVisited) 
							? stores closest_to myself.location 
							: storesIhaveNotVisited closest_to myself.location;
					}					
				}
				do goto(visitingStore);
			} else {
				do goto(visitingStore);
			}	
		}	
	}
	
	aspect standard_aspect {
		rgb stateColor <- rgb("green");
		if (thirst =0 and hunger = 0) {
			stateColor <- rgb("purple");
		} else if (thirst = 0) {
			stateColor <- rgb("blue");
		} else if (hunger = 0) {
			stateColor <- rgb("red");
		}
		
		
        draw circle(1) color:stateColor;
	}
}
	
species InformationCenter {
	list<point> askForStores(string need, Guest guest) {
		if (enable_security_guard) {
			if (flip(0.2)) {
				ask SecurityGuard {
					do setTarget(guest);
				}
			}
		}
		return Store where (each.type = need) collect each.location;
	}
	
	aspect standard_aspect {
		draw square(10) color: rgb("black");
	}
}

species Store {
	string type among: ["food", "drink"];
	
	aspect standard_aspect {
		rgb storeColor <- rgb("blue");
		if (type = "food") {
			storeColor <- rgb("red");
		}
        draw square(3) color:storeColor;
    }
}

species SecurityGuard skills: [moving] {
	Guest target <- nil; 
	
	reflex chase when: target != nil {
		if (!(dead (target)) and location distance_to target.location > 2) {
			do goto(target.location);
		} else {
			ask target {
				do die;
				myself.target <- nil;
			}
		}
	}
	
	action setTarget(Guest trg) {
		target <- trg;
	}
	
	aspect standard_aspect {
        draw circle(3) color:rgb("black");
    }
}

experiment Festival type: gui {
	parameter "Nb of guests" var: n_guests_init min: 1 max: 30;
	parameter "enable memory" var: enable_memory;
	parameter "enable security guard" var: enable_security_guard;
	
    output {
        display Festival {
            species Store aspect:standard_aspect;
	        species Guest aspect:standard_aspect;   
	        species InformationCenter aspect:standard_aspect;   
	        species SecurityGuard aspect:standard_aspect;                
        }
    }
}