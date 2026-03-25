model Queens

global {
	int N <- 8;
	init {
		create Queen number: N;
	}
}

species Queen skills: [fipa] {
	list<int> previousCols <- [];
	int row <- index;
	int col <- -1;
	point location <- table[2, row].location;
	Queen predecessor <- nil;
	Queen successor <- nil;
	
	reflex init when: time = 1 {
		predecessor <- index = 0 ? nil : list(Queen)[index - 1];
		successor <- index = N - 1 ? nil : list(Queen)[index + 1];
		if (index = 0) {
			do find_column();
		}
	}
	
	action reposition {
		col <- -1;
		do find_column();
	}
	
	action find_column {
		bool placed <- false;
		bool forward <- flip (0.5);
		int column <- forward ? 0 : N - 1;
		if (predecessor != nil and predecessor.col = -1) {
			return;
		}
		loop while: (((forward and column < N) or (!forward and column > 0)) and !placed) {
			if (is_safe(row, column) and !(previousCols contains column)) {
				col <- column;
				add column to: previousCols;
				placed <- true;
				location <- table[col, row].location;
			} else {
				column <- forward ? column + 1 : column - 1;
			}
		}
		if (placed and successor != nil) {
			do start_conversation to: [successor] protocol: 'fipa-request' performative: 'inform' contents: ["PLACED"];
		} else if (predecessor != nil and !placed) {
			previousCols <- [];
			do start_conversation to: [predecessor] protocol: 'fipa-request' performative: 'inform' contents: ["POSITION_NOT_FOUND"];
		}
	}
	
	reflex position_myself when: (!empty(informs)) {
		loop inf over: informs {
			string m <- inf.contents[0];
			switch m {
				match "PLACED" {
					do find_column();
				}
				match "POSITION_NOT_FOUND" {
					do reposition();
				}
			}
		}
	}
	
	bool is_safe (int r, int c) {
		bool safe <- true;
		Queen q <- predecessor;
		loop while: (q != nil and safe) {
			if (q.col = c or (abs(q.col - c) = abs(q.row - r))) {
				safe <- false;
			}
			q <- q.predecessor;
		}
		return safe;
	}
	
	aspect default {
		draw square(3) color: #orange;
	}
}

grid table width: N height: N {
	
}

experiment NQueens type: gui {
	parameter "Number of Queens" var: N min: 4 max: 20;
	output {
		display map {
		    grid table border: #black ;
		    species Queen aspect:default;
		}
    }
}