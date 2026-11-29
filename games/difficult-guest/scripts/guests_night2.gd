extends RefCounted
## Night two dialogue: strangers, with Bea's first visit. Ines and Dev are the
## original strangers from the first prototype; their lines are kept, with thresholds
## raised so every visit takes four to seven listening beats.

const B = preload("res://scripts/guest_builder.gd")


static func build() -> Dictionary:
	return {
		"ines": B.guest("Ines Okafor", "Retired bus driver, stops by on the way home", "stranger", 0, 6, {
			"open": B.talk("Your tea is lukewarm and your prices are a scandal. Why are you still open at this hour?", [
				B.listen("l1", "w1", "Pull up a stool. You don't have to buy anything."),
				B.listen("l2", "w1", "You're right about the price. What brought you out tonight?"),
				B.witty("r1", "c1", "Then take your scandal somewhere cheaper, madam."),
				B.witty("r2", "c2", "Cold tea for a cold face. Suits you, I think.", -2),
			]),
			"w1": B.talk("Thirty-one years on the night route. Nobody asks a driver why she's out at this hour.", [
				B.listen("l1", "w2", "What was the night route like?"),
				B.listen("l2", "w2", "Thirty-one years is a long time to keep an eye on strangers."),
				B.witty("r1", "c1", "I'd have thought a driver would have better manners."),
				B.witty("r2", "c2", "Then you've had thirty-one years to get sour, and you've made the most of them.", -2),
			]),
			"w2": B.talk("Mostly quiet. Then there's my sister. We had words at Sunday lunch, and she hasn't rung since.", [
				B.listen("l1", "w3", "What were the words about?"),
				B.listen("l2", "w3", "That's a heavy thing to carry around in your coat."),
				B.witty("r1", "c1", "Then ring her and say sorry. It isn't complicated."),
				B.witty("r2", "c2", "Sounds like she's the one with sense, then."),
			]),
			"w3": B.talk("I told her she was always the soft one, the one who needed rescuing. I said it to win. I'd like her to hear that I didn't mean it.", [
				B.listen("l1", "hold", "That's hard to say out loud. You've already started."),
				B.listen("l2", "hold", "Would she listen if you said it straight, with no argument?"),
				B.witty("r1", "c1", "Then say it to her, not to a tea seller."),
				B.witty("r2", "c2", "Well, she isn't wrong about you, is she?", -2),
			]),
			"hold": B.talk("Ines turns her cup a quarter turn on the counter and doesn't look up.", [
				B.listen("l1", "w3", "Take your time. The stall stays open till two."),
				B.listen("l2", "w3", "I'll top that up while you think it over."),
				B.witty("r1", "c1", "Are you going to say something, or just stare at my counter?"),
				B.witty("r2", "c2", "If you're done, the door is behind you."),
			]),
			"c1": B.talk("Don't lecture me. I've had lectures from better people than you.", [
				B.listen("l1", "w2", "Fair. I'll stop lecturing. Start wherever you like."),
				B.listen("l2", "hold", "Then I'll keep quiet and let you be cross."),
				B.witty("r1", "c2", "Then keep your opinions to yourself and your tea in the pot."),
				B.witty("r2", "c2", "You sell tea like it's a crime, so yes, I'm cross.", -2),
			]),
			"c2": B.talk("Right. That's enough of your service.", [
				B.listen("l1", "hold", "Sorry. That came out sharper than I meant."),
				B.listen("l2", "w2", "Okay. Let's talk about something other than prices."),
				B.witty("r1", "c1", "Enough? You've had a cup and a free seat."),
				B.witty("r2", "c2", "Then keep the seat warm for the next one who wants it.", -2),
			]),
			"reveal": B.end("I think she's given up on me. Winning that argument was the cheapest thing I've ever done, and it's cost me my sister.", "revealed", "Afraid her sister has given up on her, after winning an argument at Sunday lunch."),
			"storm": B.end("Then I'll take my cold tea somewhere else.", "stormed", "Walked out over the prices and a sharp word."),
			"leave": B.end("I'll finish this, then go. Thanks for the seat.", "left", "Left before saying much; the sister stayed unspoken."),
		}),
		"dev": B.guest("Dev Malhotra", "Student, late for a train and sure nobody understands", "stranger", 0, 6, {
			"open": B.talk("Quick one. Do you do anything without sugar, or is this stall just selling guilt?", [
				B.listen("l1", "w1", "Tell me what you're after. The next train isn't for ten minutes."),
				B.listen("l2", "w1", "There's an unsugared pot on the board. What are you rushing to?"),
				B.witty("r1", "c1", "Guilt's cheaper than your attitude. Try the bench."),
				B.witty("r2", "c2", "You're in a hurry and sneering about it. Pick one.", -2),
			]),
			"w1": B.talk("I'm not rushing. I'm avoiding a phone call. Dad's expecting my exam results, and I'm pretending the train is the problem.", [
				B.listen("l1", "w2", "What happened in the exam?"),
				B.listen("l2", "w2", "Ah. So the train's a handy excuse."),
				B.witty("r1", "c1", "Then you should have invented a better story."),
				B.witty("r2", "c2", "So you're late for your own life. Fine.", -2),
			]),
			"w2": B.talk("I missed the placement by two marks. I keep thinking he'll look at me the way he looks at a crooked wall.", [
				B.listen("l1", "w3", "Two marks is close. What did the marker say?"),
				B.listen("l2", "w3", "That's a lot to carry onto a train."),
				B.witty("r1", "c1", "Two marks is nothing. Stop being dramatic about it."),
				B.witty("r2", "c2", "Then he's a wall, and you have to live next to it."),
			]),
			"w3": B.talk("I'd like one of us to say a bad result is allowed. I don't think he has ever said that. I'm not sure I have.", [
				B.listen("l1", "hold", "It's allowed to be a bad result. I'm saying it now."),
				B.listen("l2", "hold", "Maybe ring him after the train, not before."),
				B.witty("r1", "c1", "Then say it to yourself and stop making me your audience."),
				B.witty("r2", "c2", "Oh good, a speech. Is there a bit where I fix it?", -2),
			]),
			"hold": B.talk("Dev stares at the lantern. Somewhere down the road a bus brakes.", [
				B.listen("l1", "w3", "Take a breath. The train can wait one more minute."),
				B.listen("l2", "w3", "Whenever you're ready. No pressure from the tea."),
				B.witty("r1", "c1", "You can't stand here all night. You'll miss it anyway."),
				B.witty("r2", "c2", "Staring at a lantern won't make the phone ring."),
			]),
			"c1": B.talk("You're not my counsellor. Leave it.", [
				B.listen("l1", "w2", "Fair enough. What's the one thing you'd want him to know?"),
				B.listen("l2", "hold", "Then I'll stop talking. Your tea's ready when you are."),
				B.witty("r1", "c2", "Then get off my stall and go and fail somewhere else."),
				B.witty("r2", "c2", "A bit rich, from someone who can't even order a tea.", -2),
			]),
			"c2": B.talk("Are you serious? Forget it. I'm off.", [
				B.listen("l1", "hold", "Okay. Sorry. I got that wrong."),
				B.listen("l2", "w2", "Hang on. Tell me the marks again. I'll listen this time."),
				B.witty("r1", "c1", "Off where? You'll miss the only train for twenty minutes."),
				B.witty("r2", "c2", "Good. Go on, then.", -2),
			]),
			"reveal": B.end("I'm frightened he'll decide I'm not the son he expected. I'm frightened that's already true.", "revealed", "Afraid his father has already decided he isn't the son he expected."),
			"storm": B.end("Forget the tea. I'll find a bench.", "stormed", "Stormed off, late for a train he said he didn't want."),
			"leave": B.end("The train's here. Thanks, I suppose.", "left", "Left for the train, half-said."),
		}),
		"ama": B.guest("Ama Osei", "Van driver for a parcel depot, fifteen minutes on the clock", "stranger", 0, 6, {
			"open": B.talk("Tea, please, and I'm sorry I'm in a rush. I've got fifteen minutes before the van gets clamped.", [
				B.listen("l1", "w1", "Fifteen minutes is plenty for a tea. Sugar?"),
				B.listen("l2", "w1", "Clamped? What's keeping you from the van?"),
				B.witty("r1", "c1", "Then park somewhere that doesn't need clamping."),
				B.witty("r2", "c2", "You're in a hurry and telling me about it. Efficient.", -2),
			]),
			"w1": B.talk("I used to pick orders on a floor for six years. Now I drive the van. I still hear the scanner beeping in my sleep.", [
				B.listen("l1", "w2", "Are the hours better in the van?"),
				B.listen("l2", "w2", "Six years on a scanner. No wonder the beeps stay with you."),
				B.witty("r1", "c1", "Then go back to the scanner, if you miss it so much."),
				B.witty("r2", "c2", "Scanner beeps in your sleep? Lucky you, it's a nice ringtone.", -2),
			]),
			"w2": B.talk("The van's a relief in the day, but nobody at the depot knows my name yet. I've been there four months. I say good morning to the gate, and it doesn't say it back.", [
				B.listen("l1", "w3", "The gate's a poor conversationalist. Who would say good morning to you?"),
				B.listen("l2", "w3", "Four months is a long time to wait for someone to use your name."),
				B.witty("r1", "c1", "Four months is nothing. Get a hobby and say hi to someone."),
				B.witty("r2", "c2", "Good morning to a gate. Brilliant. Shall I call the mayor?", -2),
			]),
			"w3": B.talk("I'd like to be the one who says good morning first. I keep waiting for someone to go first, and then I think I'm the only one waiting.", [
				B.listen("l1", "hold", "Then go first tomorrow. Say it to me, and I'll answer."),
				B.listen("l2", "hold", "Maybe they're waiting too. Try saying it first."),
				B.witty("r1", "c1", "Then stop waiting and go and say it. Honestly."),
				B.witty("r2", "c2", "So you're the only person in the building with manners. Impressive.", -2),
			]),
			"hold": B.talk("Ama tucks her hands into her sleeves and watches the cup steam.", [
				B.listen("l1", "w3", "Take a minute. The cup's not going anywhere."),
				B.listen("l2", "w3", "Warm your hands. There's no hurry on this side of the counter."),
				B.witty("r1", "c1", "Are you going to finish a sentence, or just warm your sleeves?"),
				B.witty("r2", "c2", "Your fifteen minutes are gone. The van's still clamped."),
			]),
			"c1": B.talk("Don't tell me what to do with my own morning. I've had enough of that from managers.", [
				B.listen("l1", "w2", "Fair. Tell me what you'd want someone to say."),
				B.listen("l2", "hold", "Then I'll keep my mouth shut for a bit."),
				B.witty("r1", "c2", "Then manage your own van."),
				B.witty("r2", "c2", "Managers, gates, scanners. You must be a fun case.", -2),
			]),
			"c2": B.talk("Right. I'm going. Fifteen minutes, gone.", [
				B.listen("l1", "hold", "Wait, I'm sorry. Have the tea, on me. Fifteen minutes is a long time to rush."),
				B.listen("l2", "w2", "Don't go. Tell me about the depot, from the start."),
				B.witty("r1", "c1", "Then stay and be sorry. I'll be in the van."),
				B.witty("r2", "c2", "Go on, then. The gate's expecting you.", -2),
			]),
			"reveal": B.end("I think they didn't say hello because they're scared to be wrong about me. And I'm scared they're right.", "revealed", "Afraid the depot doesn't want her, and that the silence means she has already been judged."),
			"storm": B.end("Fine. Good morning to nobody, then.", "stormed", "Stormed off, sure nobody at the depot wants to hear from her."),
			"leave": B.end("I'd better go. The van's still clamped, and so am I.", "left", "Left in a hurry, the gate still silent."),
		}),
		"joss": B.guest("Joss Hale", "Musician with a van outside, loading gear up the stairs", "stranger", -1, 6, {
			"open": B.talk("Is this tea or a sermon? I've been carrying speakers up the stairs for an hour, and I'm not in the mood.", [
				B.listen("l1", "w1", "Sit down, and I'll make it easier. Tea first, sermon never."),
				B.listen("l2", "w1", "An hour of stairs. Which gig was it?"),
				B.witty("r1", "c1", "Then carry the speakers somewhere quieter."),
				B.witty("r2", "c2", "A sermon would be quieter than your van, to be fair.", -2),
			]),
			"w1": B.talk("A little pub in the next town, eighty people, half of them talking over the bass. We were good. Nobody has asked how we were good.", [
				B.listen("l1", "w2", "How were you good? Tell me the best bit."),
				B.listen("l2", "w2", "Eighty people, half of them talking. That's a hard room to play for."),
				B.witty("r1", "c1", "Half the room was talking because you were rubbish."),
				B.witty("r2", "c2", "So you were good in your own head. Lovely.", -2),
			]),
			"w2": B.talk("We've been a band for nine years. Nobody has asked for a new song in two. I write them in the van and then I don't play them anywhere.", [
				B.listen("l1", "w3", "Where do the songs go, after the van?"),
				B.listen("l2", "w3", "Two years without a new song. You must be carrying a lot of them."),
				B.witty("r1", "c1", "Then play them in the van and stop whining about it."),
				B.witty("r2", "c2", "Nobody asks for songs nobody plays, Joss. Basic maths.", -2),
			]),
			"w3": B.talk("The bass player says I've got the best tunes and the worst timing. He's right. I'm scared I'm only good in the van, where nobody can tell me to stop.", [
				B.listen("l1", "hold", "Then play one for me. I'll tell you when to stop."),
				B.listen("l2", "hold", "Timing can be learned. A good tune is harder to find."),
				B.witty("r1", "c1", "So you're a bad musician and a good moaner. Got it."),
				B.witty("r2", "c2", "The bass player's right. You're hard to play with.", -2),
			]),
			"hold": B.talk("Joss taps the lid of the speaker case, three quick beats, then stops, embarrassed.", [
				B.listen("l1", "w3", "Do it again. That's a nice rhythm."),
				B.listen("l2", "w3", "Keep going. I'm listening."),
				B.witty("r1", "c1", "Are you going to play, or just knock on the box?"),
				B.witty("r2", "c2", "That's not a song, that's a fidget. Stop it.", -2),
			]),
			"c1": B.talk("Don't do that. I know exactly what I sound like.", [
				B.listen("l1", "w2", "Then tell me what you want to sound like."),
				B.listen("l2", "hold", "Then I'll shut up for a bit. Sorry."),
				B.witty("r1", "c2", "Then sound like someone with manners."),
				B.witty("r2", "c2", "Then stop sounding like a dropped amp.", -2),
			]),
			"c2": B.talk("Right. Speakers in, tea out, that's me done.", [
				B.listen("l1", "hold", "Stay for one tune. You can leave after the chorus."),
				B.listen("l2", "w2", "Hang on. What's the song you haven't played yet?"),
				B.witty("r1", "c1", "Done? You haven't even started being interesting."),
				B.witty("r2", "c2", "Good. The van's got your name on the seat.", -2),
			]),
			"reveal": B.end("I think I'm only bold where nobody's listening. I'm frightened the songs are rubbish, and that's why nobody asks.", "revealed", "Afraid his new songs are not good enough to play to anyone."),
			"storm": B.end("Fine. I'll play it to the speakers, then.", "stormed", "Stormed off, sure no one wants the songs."),
			"leave": B.end("Right, I'm loading up. Cheers for the tea.", "left", "Left to load the van, the songs still unplayed."),
		}),
		"bea": B.guest("Bea Lindqvist", "Regular, runs the bookshop round the corner, sharp tongue", "regular", 0, 6, {
			"open": B.talk("You've put too much lemon in this. Did your mother teach you nothing, or did you skip that lesson?", [
				B.listen("l1", "w1", "Tell me how it should be. I'd rather learn from you."),
				B.listen("l2", "w1", "Then tell me what your family taught you first."),
				B.witty("r1", "c1", "My mother taught me to mind my own business. You should try it."),
				B.witty("r2", "c2", "Lemon's a matter of taste, and yours went out with the last century.", -2),
			]),
			"w1": B.talk("My husband made it my way. Half a lemon and a pinch of something you won't guess. I'd like someone to know it isn't just lemon.", [
				B.listen("l1", "w2", "What's the pinch? You can tell me."),
				B.listen("l2", "w2", "That sounds like a recipe worth passing on."),
				B.witty("r1", "c1", "Then he made it wrong. Nobody has a secret ingredient any more."),
				B.witty("r2", "c2", "Half a lemon. Lovely. Maybe he should have run a stall.", -2),
			]),
			"w2": B.talk("Cardamom. Nobody else in my family bothers. My children want it on their phones, and I won't hand a recipe to a screen.", [
				B.listen("l1", "w3", "Could you write it down with them, at your kitchen table?"),
				B.listen("l2", "w3", "That's a lot of recipe for one person to be holding."),
				B.witty("r1", "c1", "Then give them the phone and stop being precious about the cardamom."),
				B.witty("r2", "c2", "Your children don't want a recipe. They want you to ring them back."),
			]),
			"w3": B.talk("When I'm gone, the tea goes with me, and nobody will know it ever had a second ingredient.", [
				B.listen("l1", "hold", "Then teach me the pinch. I'll get it wrong, and you can shout at me."),
				B.listen("l2", "hold", "I'll remember it. Tell me again so I get it right."),
				B.witty("r1", "c1", "Don't be morbid over a cup of tea. It's a bit much."),
				B.witty("r2", "c2", "Oh, now we're at the dramatics. Pass the sugar, then.", -2),
			]),
			"hold": B.talk("Bea looks at the teapot as if it has let her down, and then, slowly, it hasn't.", [
				B.listen("l1", "w3", "Take your time. I can wait until the pot is properly warm."),
				B.listen("l2", "w3", "No hurry. There's no queue behind you tonight."),
				B.witty("r1", "c1", "Are you going to say something useful, or stare at the pot?"),
				B.witty("r2", "c2", "Don't expect a tip if you keep staring at me like that."),
			]),
			"c1": B.talk("Mind your own tea. I've been drinking it since before you were born, dear.", [
				B.listen("l1", "w2", "Fair. You know this better than me. What's the secret?"),
				B.listen("l2", "hold", "Then I'll leave the tea alone and let you have your say."),
				B.witty("r1", "c2", "Being sure of yourself doesn't make you right about lemons, Bea."),
				B.witty("r2", "c2", "You talk like someone who has never made tea for a whole family.", -2),
			]),
			"c2": B.talk("Well. That's the thanks I get for forty years of tea.", [
				B.listen("l1", "hold", "I'm sorry. I was rude about the lemon. The tea's lovely, honestly."),
				B.listen("l2", "w2", "Forty years is a lot of tea. What was it like at the start?"),
				B.witty("r1", "c1", "Lovely? You're only saying that because you want a tip."),
				B.witty("r2", "c2", "Then drink up and go back to your bookshop, dear.", -2),
			]),
			"reveal": B.end("I'm frightened I'm the last one holding this recipe, and nobody will think to ask. Being asked would be enough.", "revealed", "Afraid she is the last to hold a family recipe, and that nobody will ask for it."),
			"storm": B.end("I'll buy my tea from the supermarket, then. It'll taste of nothing.", "stormed", "Stormed off, insisting the tea tastes of nothing."),
			"leave": B.end("Well. I've got a book to sell. Mind the lemon next time.", "left", "Left with a dry remark about the lemon."),
		}, {
			"stormed": "open_after_storm",
			"revealed": "open_after_reveal",
		}, {
			"open_after_storm": B.talk("You walked off last time, so I'm not expecting much. Lemon, please, and no lectures this time.", [
				B.listen("l1", "w1", "Deal. Tell me what I got wrong last time."),
				B.listen("l2", "w1", "I was rude. Tell me how you like it, and I'll get it right."),
				B.witty("r1", "c1", "Then you'll get what you're given, dear."),
				B.witty("r2", "c2", "Then I'll keep the lemon for myself. Lovely, isn't it?", -2),
			]),
			"open_after_reveal": B.talk("You said something about your husband last time. I've been thinking about the lemon ever since.", [
				B.listen("l1", "w2", "Tell me more about the lemon, the way he made it."),
				B.listen("l2", "w1", "I'm glad you told me. Tell me the rest."),
				B.witty("r1", "c1", "Then you're still on about a lemon. Sad."),
				B.witty("r2", "c2", "Then it was a sad little story, and you've told it twice.", -2),
			]),
		}),
	}
