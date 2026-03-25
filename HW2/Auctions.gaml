/**
* Name: Auctions
* Based on the internal empty template. 
* Author: bakalis
* Tags: 
*/


model Auctions

global {
	list<string> availableGenres <- ["Games", "Art", "Cars", "Real Estate", "Electronics"];
	string dutch <- "Dutch";
	string japanese <- "Japanese";
	string sealedBid <- "Sealed Bid";
	list<string> auctionTypes <- [dutch, japanese, sealedBid];	
	list<Auction> auctions <- [];
	string interested <- "Interested";
	string accept <- "Accept";
	string reject <- "Reject";
	
	init {
		create Bidder number: 2 with:(interestingGenres: ["Games", "Art"]);
		create Bidder number: 2 with:(interestingGenres: ["Cars", "Real Estate"]);
		create Bidder number: 2 with:(interestingGenres: ["Art", "Electronics"]);
		create Bidder number: 2 with:(interestingGenres: ["Electronics", "Real Estate"]);
		create Bidder number: 2 with:(interestingGenres: ["Cars", "Games"]);
		create AuctionItem with: (genre: "Cars", name: "Honda Civic", minimumPrice: 10000, maximumPriceForBidder: 20000);
		create AuctionItem with: (genre: "Real Estate", name: "Apartment", minimumPrice: 40000, maximumPriceForBidder: 80000);
		create AuctionItem with: (genre: "Games", name: "PlayStation 5", minimumPrice: 900, maximumPriceForBidder: 1800);
		create AuctionItem with: (genre: "Art", name: "Mona Lisa", minimumPrice: 60000, maximumPriceForBidder: 120000);
		create AuctionItem with: (genre: "Electronics", name: "MacBook Air", minimumPrice: 800, maximumPriceForBidder: 1600);
		create Auctioneer;
	}
}

species Auctioneer skills:[fipa] {
	
	reflex start_auction when: flip(0.05) {
		AuctionItem item <- (1 among list(AuctionItem))[0];
		string auctionType <- (1 among auctionTypes)[0];
		Auction auction <- createAuctionForSpecificAuctionType(auctionType, item);
		add auction to: auctions;
		int auctionIndex <- auctions index_of auction;		
		do start_conversation to: list(Bidder) protocol: 'fipa-iterated-contract-net' performative: 'inform' contents: [auctionIndex, item.genre, item.name];
		write "Initiating Action of type: " + auctionType + " for item: " + item.name;
	}
	
	reflex getInterestedBiddersMessage when: !(empty(informs)) {
		loop inf over: informs {
			Auction specificAuction <- auctions at (inf.contents[0] as int);
			write "Bidder: " + inf.sender + " is interested in the auction with id: " + inf.contents[0];
			write "Sending cfp with price: " + specificAuction.currentPrice + " to: " + inf.sender + "for auction id: " + inf.contents[0];
			do cfp message: inf contents: [inf.contents[0], specificAuction.type, specificAuction.currentPrice];
			string dummy <- inf.contents;
		}
	}
	
	reflex getProposals when: !(empty(proposes)) {
		map<int, list<message>> messagesPerAuction;
		loop proposeMsg over: proposes {
			int auctionIndex <- proposeMsg.contents[0] as int;
			Auction specificAuction <- auctions at auctionIndex;
			list<message> messages <- messagesPerAuction[auctionIndex];
			switch (specificAuction.type) {
				match dutch {
					do handleDutchProposal(messages, proposeMsg, specificAuction, auctionIndex);
				}
				match japanese {
					do handleJapaneseProposal(messages, proposeMsg, specificAuction, auctionIndex);
				}
				match sealedBid {
					do handleSealedBidProposal(messages, proposeMsg, specificAuction, auctionIndex);
				}
			}
			messagesPerAuction[auctionIndex] <- messages;
		}
		loop k over: messagesPerAuction.keys() {
			int auctionIndex <- k;
			Auction specificAuction <- auctions at auctionIndex;
			if (specificAuction.acceptedWinner = nil) {
				switch (specificAuction.type) {
					match dutch {
						do cfpForDutch(specificAuction, messagesPerAuction, k);
					}
					match japanese {
						do cfpForJapanese(specificAuction, messagesPerAuction, k);
					}
					// sealed bid always has a winner (biggest bid)
				}
			} else { // We have a winner and we need to inform all the participants
				loop v over: messagesPerAuction[k] {
					if (v.sender = specificAuction.acceptedWinner) {
						float soldPrice <- specificAuction.type = sealedBid ? specificAuction.maximumBid : specificAuction.currentPrice;
						write "Accepting the proposal of the winner! " + v.sender + " for auction id: " + auctionIndex + " for item: " + specificAuction.item.name + " price sold: " + soldPrice;
						do accept_proposal  message: v contents: [specificAuction.item.name];
					} else {
						write "Rejecting the proposal of the loser! " + "for auction id: " + auctionIndex;
						do reject_proposal  message: v contents: [specificAuction.item.name];
					}
				}
			}
		}
	}
	
	action handleDutchProposal(list<message> messages, message proposeMsg, Auction specificAuction, int auctionIndex) {
		switch proposeMsg.contents[1] {
			match accept {
				write "Got Accept Answer from: " + proposeMsg.sender + "for auction id: " + auctionIndex;
				if (specificAuction.acceptedWinner = nil) {
					specificAuction.acceptedWinner <- proposeMsg.sender;
				}
			}
			match reject {
				write "Got Reject Answer from: " + proposeMsg.sender + "for auction id: " + auctionIndex;
			}
		}
		add proposeMsg to: messages;
	}
	
	action handleSealedBidProposal(list<message> messages, message proposeMsg, Auction specificAuction, int auctionIndex) {
		float bid <- proposeMsg.contents[1] as float;
		if (bid > specificAuction.maximumBid) {
			specificAuction.maximumBid <- bid;
			specificAuction.acceptedWinner <- proposeMsg.sender;
		}
		add proposeMsg to: messages;
	}
	
	action handleJapaneseProposal(list<message> messages, message proposeMsg, Auction specificAuction, int auctionIndex) {
		switch proposeMsg.contents[1] {
			match accept {
				if (!specificAuction.accepted and specificAuction.acceptedWinner = nil) {
					specificAuction.acceptedWinner <- proposeMsg.sender;
					specificAuction.accepted <- true;
				} else {
					specificAuction.acceptedWinner <- nil;
				}
				add proposeMsg to: messages;
			}
			match reject {
				do reject_proposal message: proposeMsg contents: [specificAuction.item.name];
			}
		}
	}
	
	action cfpForDutch(Auction specificAuction, map<int, list<message>> messagesPerAuction, int auctionIndex) {
		specificAuction.currentPrice <- specificAuction.currentPrice - (specificAuction.currentPrice * 0.1);
		bool continueAuction <- specificAuction.currentPrice >= specificAuction.item.minimumPrice;
		loop v over: messagesPerAuction[auctionIndex] {
			if (continueAuction) {
				write "Sending cfp with price: " + specificAuction.currentPrice + " to: " + v.sender + "for auction id: " + auctionIndex;
				do cfp message: v contents: [v.contents[0], specificAuction.type, specificAuction.currentPrice]; //send cfps with lowered price
			} else {
				do reject_proposal message: v contents: [specificAuction.item.name];
			}
		}
	}
	
	action cfpForJapanese(Auction specificAuction, map<int, list<message>> messagesPerAuction, int auctionIndex) {
		specificAuction.currentPrice <- specificAuction.currentPrice + (specificAuction.currentPrice * 0.1);
		loop v over: messagesPerAuction[auctionIndex] {
			write "Sending cfp with price: " + specificAuction.currentPrice + " to: " + v.sender + "for auction id: " + auctionIndex;
			specificAuction.accepted <- false;
			do cfp message: v contents: [v.contents[0], specificAuction.type, specificAuction.currentPrice]; //send cfps with increased price
		}
	}
	
	Auction createAuctionForSpecificAuctionType (string auctionType, AuctionItem item) {
		switch (auctionType) {
			match dutch {
				create Auction number: 1 with: (item: item, type: auctionType, currentPrice: 5 * item.minimumPrice) returns: auction;
				return auction[0];
			}
			match japanese {
				create Auction number: 1 with: (item: item, type: auctionType, currentPrice: item.minimumPrice) returns: auction;
				return auction[0];
			}
			match sealedBid {
				create Auction number: 1 with: (item: item, type: auctionType, currentPrice: 2 * item.minimumPrice) returns: auction;
				return auction[0];
			}
		}
	}
}

species Bidder skills:[fipa] {
	list<string> interestingGenres;
	
	reflex read_auctions when: (!empty(informs)) {
		loop infMsg over: informs {
			if infMsg.contents[1] contains_any interestingGenres  {
				do inform message: infMsg contents: [infMsg.contents[0], interested];
			}
		}
	}
	
	reflex read_proposals when: (!empty(cfps)) {
		loop cfpMsg over: cfps {
			string auctionType <- cfpMsg.contents[1];
			switch auctionType {
				match dutch {
					int auctionIndex <- cfpMsg.contents[0] as int;
					AuctionItem item <- (auctions at auctionIndex).item;
					float maxPrice <- rnd(item.minimumPrice, item.maximumPriceForBidder) as float;
					float currentPrice <- cfpMsg.contents[2] as float;
					string outcome <- currentPrice <= maxPrice ? accept : reject;
					write name + ": Current Price: " + (currentPrice as string) + ", maxPrice: " + (maxPrice as string) + " outcome: " + outcome;
					do propose message: cfpMsg contents: [cfpMsg.contents[0], outcome];		
				}
				match japanese {
					int auctionIndex <- cfpMsg.contents[0] as int;
					AuctionItem item <- (auctions at auctionIndex).item;
					float maxPrice <- rnd(item.minimumPrice, item.maximumPriceForBidder) as float;
					float currentPrice <- cfpMsg.contents[2] as float;
					string outcome <- currentPrice <= maxPrice ? accept : reject;
					write name + ": Current Price: " + (currentPrice as string) + ", maxPrice: " + (maxPrice as string) + " outcome: " + outcome;
					do propose message: cfpMsg contents: [cfpMsg.contents[0], outcome];
				}
				match sealedBid {
					int auctionIndex <- cfpMsg.contents[0] as int;
					AuctionItem item <- (auctions at auctionIndex).item;					
					float price <- rnd(item.minimumPrice, item.maximumPriceForBidder) as float;
					write name + ": Proposing price: " + price;
					do propose message: cfpMsg contents: [cfpMsg.contents[0], price];
				}
			}
		}
	}
	
	reflex handleAcceptProposals when: !empty(accept_proposals) {
		loop acptMsg over: accept_proposals {
			write name + ": I won the auction for: " + acptMsg.contents[0];
		}
	}
	
	reflex handleRejectProposals when: !empty(reject_proposals) {
		loop rjctMsg over: reject_proposals {
			write name + ": I lost the auction for: " + rjctMsg.contents[0];
		}
	}
}

species Auction {
	AuctionItem item;
	string type;
	float currentPrice;
	float maximumBid;
	bool accepted <- false;
	Bidder acceptedWinner <- nil;
}

species AuctionItem {
	string genre;
	int minimumPrice;	
	int maximumPriceForBidder;
}


experiment Auctions {}