extends RefCounted
## Night one dialogue: the easier visits. Corin and Harlan's first visits are here,
## and both come back later with memory of this night.

const B = preload("res://scripts/guest_builder.gd")


static func build() -> Dictionary:
	return {
		"tomas": B.guest("Tomas", "Old friend, just off the night depot shift", "friend", 0, 4, {
			"open": B.talk("Evening. Two sugars, and no lecture about my teeth. I've had a shift.", [
				B.listen("l1", "w1", "Sit down. Tell me about the shift."),
				B.listen("l2", "w1", "Sugar's in. What kind of night was it?"),
				B.witty("r1", "c1", "Sugar? You'd sweeten a wet bin bag if it came with a biscuit."),
				B.witty("r2", "c2", "You look like you lost an argument with a parking meter.", -2),
			]),
			"w1": B.talk("Same as ever, except they moved me to nights. Nobody rings me on a Tuesday now.", [
				B.listen("l1", "w2", "Who used to ring you on a Tuesday?"),
				B.listen("l2", "w2", "That's a long stretch of quiet. I'm sorry, Tomas."),
				B.witty("r1", "c1", "Nobody rings a man who moans down the phone for forty minutes."),
				B.witty("r2", "c2", "Then get a hobby. Or a louder friend.", -2),
			]),
			"w2": B.talk("The lads, mostly. We had a Thursday rule. Then the rule went quiet, and so did I.", [
				B.listen("l1", "w3", "What was the Thursday rule?"),
				B.listen("l2", "w3", "Then bring it back. This Thursday, after your shift."),
				B.witty("r1", "c1", "Rules are for people with nothing better to do on a Thursday."),
				B.witty("r2", "c2", "So you went quiet first. Don't blame the lads for that."),
			]),
			"w3": B.talk("It was a pint and a bad crossword. I didn't think it mattered until it stopped.", [
				B.listen("l1", "hold", "It mattered to me too. I noticed the gap."),
				B.listen("l2", "hold", "Pour yourself a cup. Let's sit here a minute."),
				B.witty("r1", "c1", "Then why are you telling a tea seller about it at midnight?"),
				B.witty("r2", "c2", "Crosswords. Lovely. Do you want a medal?", -2),
			]),
			"hold": B.talk("Neither of you says anything for a moment. The kettle ticks as it cools.", [
				B.listen("l1", "w3", "Take your time. I'm not going anywhere."),
				B.listen("l2", "w3", "No need to fill the quiet. Drink your tea."),
				B.witty("r1", "c1", "Are you going to talk, or sulk into your sugar?"),
				B.witty("r2", "c2", "Right. I'll go, then, and you can sulk on your own."),
			]),
			"c1": B.talk("Don't do that. You know what I'm like at the end of a shift, and you're not helping.", [
				B.listen("l1", "w2", "Fair. I'm tired too. Let's start again."),
				B.listen("l2", "hold", "Okay. I'll stop talking for a bit."),
				B.witty("r1", "c2", "Then don't come round here looking for sympathy."),
				B.witty("r2", "c2", "You're a hard man to be kind to, Tomas.", -2),
			]),
			"c2": B.talk("Right. Brilliant. That's me told, then.", [
				B.listen("l1", "hold", "I didn't mean it like that. Sorry."),
				B.listen("l2", "w2", "You're right, I've been short with you too. Let's reset."),
				B.witty("r1", "c1", "You're not much fun when you're bristling either."),
				B.witty("r2", "c2", "Then sulk on, mate. The tea's going cold.", -2),
			]),
			"reveal": B.end("Truth is, I'm scared the Thursday was the only thing keeping us friends. And I think I'm the one who let it slip.", "revealed", "Afraid the friendship only lasted on a habit, and that he let the habit go."),
			"storm": B.end("Right. Tea's on me, then. I'll see myself out.", "stormed", "Walked out after a sharp word about the crossword."),
			"leave": B.end("I'd better get going. Cheers for the tea.", "left", "Left quietly, still a bit short with the tea seller."),
		}),
		"nell": B.guest("Nell Abara", "Baker's apprentice, her first night off in a month", "stranger", 0, 4, {
			"open": B.talk("One milky tea, please, and don't ask how my day went. I'm not in the mood to be cheerful.", [
				B.listen("l1", "w1", "Milky, coming up. Sit where you like."),
				B.listen("l2", "w1", "Bad day? Tell me the worst bit while I make the tea."),
				B.witty("r1", "c1", "Cheerful is free here, love. Try it."),
				B.witty("r2", "c2", "Bad mood and a milky tea. Charming combination.", -2),
			]),
			"w1": B.talk("The head baker says I'm slow. She says it in front of the customers, so they think it's my fault.", [
				B.listen("l1", "w2", "What does slow look like to her?"),
				B.listen("l2", "w2", "That's a rotten thing to do in front of people."),
				B.witty("r1", "c1", "Maybe you are slow. Speed up and stop whining."),
				B.witty("r2", "c2", "Customers don't care about your baker, sweetheart."),
			]),
			"w2": B.talk("I measure the flour by eye, because she won't let me weigh it. I'm sure she's right, and I'm sure I'm wrong, both at once.", [
				B.listen("l1", "w3", "Eye-measuring is a skill. Why won't she let you learn it properly?"),
				B.listen("l2", "w3", "That's a hard place to stand, between two things."),
				B.witty("r1", "c1", "Then learn to weigh it, and stop writing essays about it."),
				B.witty("r2", "c2", "Eye-measuring? You'd do better with a ruler.", -2),
			]),
			"w3": B.talk("Last week the bread didn't rise, and she said it was my hands. I haven't stopped thinking about that since.", [
				B.listen("l1", "hold", "Your hands made good bread for three years, I'd guess."),
				B.listen("l2", "hold", "That's a lot of thinking about one loaf."),
				B.witty("r1", "c1", "Then stop thinking about it and get on with the next loaf."),
				B.witty("r2", "c2", "It was probably your hands. Bakers are very particular."),
			]),
			"hold": B.talk("Nell pulls her sleeve over her knuckles and looks at the lantern.", [
				B.listen("l1", "w3", "Take your time. The tea's hot enough to wait."),
				B.listen("l2", "w3", "I'll pour yours slowly. No rush at this end."),
				B.witty("r1", "c1", "Are you going to drink that, or just hold it?"),
				B.witty("r2", "c2", "Staring won't get you a faster tea."),
			]),
			"c1": B.talk("Don't talk to me like the head baker does. I get enough of that.", [
				B.listen("l1", "w2", "Fair enough. Start from the flour, if you like."),
				B.listen("l2", "hold", "Then I'll stop. Drink your tea first."),
				B.witty("r1", "c2", "Then go and be slow somewhere else."),
				B.witty("r2", "c2", "You're a tough crowd for a Tuesday."),
			]),
			"c2": B.talk("Right. Thanks for the tea, then. I'll find a quieter stall.", [
				B.listen("l1", "hold", "Sorry. That came out wrong. Please stay for the tea."),
				B.listen("l2", "w2", "I was short with you. Tell me about the flour again."),
				B.witty("r1", "c1", "Quieter? You're ruining my customer numbers."),
				B.witty("r2", "c2", "Quieter suits you, I think.", -2),
			]),
			"reveal": B.end("I'm frightened I'm not good at this, and that everyone can see it except me. The bread is the only proof I've got.", "revealed", "Afraid she is not good enough at baking, and that everyone has noticed."),
			"storm": B.end("Fine. I'll get my own milk, then.", "stormed", "Walked out after a sharp word about the flour."),
			"leave": B.end("I'd better get back. Thanks for the tea.", "left", "Left before the milk was cold, still sure she is slow."),
		}),
		"pip": B.guest("Pip Lowry", "Fifteen, waiting for a lift, phone nearly flat", "stranger", 0, 4, {
			"open": B.talk("Is this the stall with hot chocolate? The sign says so, and nobody's here.", [
				B.listen("l1", "w1", "It is. The machine's slow, but it works. Sit down."),
				B.listen("l2", "w1", "We do. Sorry about the sign. What's the lift situation?"),
				B.witty("r1", "c1", "Then go and wait for your lift in the rain."),
				B.witty("r2", "c2", "Do you always moan at strangers, or is it a special occasion?"),
			]),
			"w1": B.talk("My mum's late, the phone's on three percent, and I've been told twice this week to just be patient.", [
				B.listen("l1", "w2", "Patience is a lot to ask at fifteen. What's the rush?"),
				B.listen("l2", "w2", "Three percent is a tense number. Have you got a charger?"),
				B.witty("r1", "c1", "Then be patient. Problem solved."),
				B.witty("r2", "c2", "Twice this week? You're getting your money's worth."),
			]),
			"w2": B.talk("The science project is due Friday. I haven't started it. Gran is the one who asked me to do it properly.", [
				B.listen("l1", "w3", "What's the project on?"),
				B.listen("l2", "w3", "So she's counting on you. That's a lot to carry on a Wednesday."),
				B.witty("r1", "c1", "Then start it. Honestly, it's not a hard question."),
				B.witty("r2", "c2", "So you're behind and sulking about it. Classic.", -2),
			]),
			"w3": B.talk("If I fail, she'll stop saying I'm clever. She says it every time I visit. I don't think she means it as a test.", [
				B.listen("l1", "hold", "She sounds proud of you. Being clever isn't the same as finishing."),
				B.listen("l2", "hold", "Maybe she'd rather you finished than impressed her."),
				B.witty("r1", "c1", "Then stop taking every word she says to heart."),
				B.witty("r2", "c2", "Clever is a low bar for a brain like yours, then.", -2),
			]),
			"hold": B.talk("Pip turns the phone face down on the counter, then turns it back up to check the screen.", [
				B.listen("l1", "w3", "Take your time. The lift will show up, and so will the chocolate."),
				B.listen("l2", "w3", "Nothing is due while you're standing at my stall."),
				B.witty("r1", "c1", "Are you going to say something, or check your phone again?"),
				B.witty("r2", "c2", "You'll miss the lift staring at that screen."),
			]),
			"c1": B.talk("Don't do the grown-up voice. I've had it all week from everyone.", [
				B.listen("l1", "w2", "Fair. What's the bit you're dreading most?"),
				B.listen("l2", "hold", "Okay. I'll stop. Have the chocolate, it's on the house."),
				B.witty("r1", "c2", "Then go and sulk in the rain."),
				B.witty("r2", "c2", "You're a lot of attitude for a hot chocolate."),
			]),
			"c2": B.talk("Whatever. I'm going to wait outside.", [
				B.listen("l1", "hold", "Sorry. Stay inside where it's warm. The chocolate's on me."),
				B.listen("l2", "w2", "Hang on. Tell me about the project. I'll listen this time."),
				B.witty("r1", "c1", "Outside's where I'm going, and you can't stop me."),
				B.witty("r2", "c2", "Good. Wait outside with your dead phone.", -2),
			]),
			"reveal": B.end("If I finish it badly, I'm letting her down twice. I'd rather she was disappointed in the project than in me.", "revealed", "Afraid a weak project will disappoint his gran and end her saying he is clever."),
			"storm": B.end("Fine. Keep your chocolate.", "stormed", "Stormed out into the rain, phone at three percent."),
			"leave": B.end("Lift's here. Bye, I guess.", "left", "Left for a lift, the project still unstarted."),
		}),
		"marek": B.guest("Marek Dvorak", "Taxi driver between fares, wants a quick tea", "stranger", 0, 5, {
			"open": B.talk("Tea, strong, no lectures. I've got four minutes before the next fare calls.", [
				B.listen("l1", "w1", "Four minutes is enough for a strong one. Here you go."),
				B.listen("l2", "w1", "Strong, no lectures. Easy. Where's the next fare going?"),
				B.witty("r1", "c1", "Then drink it standing up and get out of my way."),
				B.witty("r2", "c2", "Strong, rude, and nobody's allowed to finish a sentence. Got it.", -2),
			]),
			"w1": B.talk("My daughter moves to Lisbon in March. She's excited. I'm pretending to be excited, which takes more effort than the cab.", [
				B.listen("l1", "w2", "Is she going with a plan, or just going?"),
				B.listen("l2", "w2", "That's a lot of being happy on someone else's behalf."),
				B.witty("r1", "c1", "Then go to Lisbon with her, and stop being a martyr."),
				B.witty("r2", "c2", "Lisbon is a flight, Marek, not a funeral.", -2),
			]),
			"w2": B.talk("She has a flat and a job. I have a spare room and a radio. I keep asking the questions a father is supposed to ask, and I get the same answers.", [
				B.listen("l1", "w3", "What question do you wish you could ask?"),
				B.listen("l2", "w3", "The spare room sounds like it's been waiting a long time."),
				B.witty("r1", "c1", "Then ask a better question. Stop reading from the list."),
				B.witty("r2", "c2", "A radio and a spare room. Riveting. Is there a tip for that?"),
			]),
			"w3": B.talk("I'd like her to call me when she's lost. Not to tell me she's fine. I want to be the one she calls when she's lost.", [
				B.listen("l1", "hold", "Then tell her that. Plainly. You're allowed to ask for it."),
				B.listen("l2", "hold", "That's a fair thing to want from your daughter."),
				B.witty("r1", "c1", "Then wait for the phone to ring. Good luck."),
				B.witty("r2", "c2", "Calling your daughter when she's lost? Sounds like homework."),
			]),
			"hold": B.talk("Marek drums two fingers on the counter, then stops, as though someone has told him to.", [
				B.listen("l1", "w3", "Take your time. The fare can wait four minutes more."),
				B.listen("l2", "w3", "No rush. It won't go cold until you've finished."),
				B.witty("r1", "c1", "Are you finished with the drumming, or should I call the next fare?"),
				B.witty("r2", "c2", "Stop tapping. I can hear your meter ticking from here.", -2),
			]),
			"c1": B.talk("Don't be clever with me. I've driven this city for twenty-two years.", [
				B.listen("l1", "w2", "Twenty-two years. What was she like in the back seat as a kid?"),
				B.listen("l2", "hold", "Then I'll stop being clever. Drink your tea."),
				B.witty("r1", "c2", "Then drive the city and stop telling me about it."),
				B.witty("r2", "c2", "Twenty-two years of being grumpy. Impressive.", -2),
			]),
			"c2": B.talk("Right. That's me gone, then. Keep the change.", [
				B.listen("l1", "hold", "Wait, I'm sorry. Keep the change, but stay for one sip."),
				B.listen("l2", "w2", "Don't go yet. What's she most excited about?"),
				B.witty("r1", "c1", "Keep your change. I'll keep my opinions."),
				B.witty("r2", "c2", "Go on, then. The door's where it was.", -2),
			]),
			"reveal": B.end("I'm frightened she'll stop calling once she has a new life. I'd rather she was homesick for me than fine without me.", "revealed", "Afraid his daughter will stop calling once she has her own life in Lisbon."),
			"storm": B.end("Keep the change, then. Keep the lot.", "stormed", "Stormed out, the tea still hot and a fare waiting."),
			"leave": B.end("Four minutes are up. Cheers.", "left", "Left as the next fare called, the phone call still unsaid."),
		}),
		"corin": B.guest("Corin Vale", "Night porter from the flats opposite, checks the lamp every hour", "regular", 0, 5, {
			"open": B.talk("Your lamp is flickering. I've watched it for ten minutes, and I'd like it looked at before I say anything else.", [
				B.listen("l1", "w1", "Thanks for telling me. I'll swap the bulb before the next pot."),
				B.listen("l2", "w1", "You've watched it for ten minutes? Tell me what you saw."),
				B.witty("r1", "c1", "Then go and watch something else. The lamp is fine."),
				B.witty("r2", "c2", "Ten minutes on a lamp? Your evenings must be thrilling.", -2),
			]),
			"w1": B.talk("They've given me a new contract. Forty pages. Every paragraph ends with 'confirm you are able'. I have been able for twenty-six years.", [
				B.listen("l1", "w2", "Forty pages is a lot to read at this hour. What's in it?"),
				B.listen("l2", "w2", "Twenty-six years, and they want you to confirm it on paper."),
				B.witty("r1", "c1", "Then confirm it and stop complaining about paperwork."),
				B.witty("r2", "c2", "Paperwork gets everyone. Sign it and be done."),
			]),
			"w2": B.talk("I've read it four times. Every time I reach the last page I want to ask someone whether they're sure. Nobody's here to ask but you.", [
				B.listen("l1", "w3", "What would you ask them, if you could?"),
				B.listen("l2", "w3", "Ask me. We'll read it together, one line at a time."),
				B.witty("r1", "c1", "You're asking a tea seller about your contract? Remarkable."),
				B.witty("r2", "c2", "Then ask the lamp. It's got more sense than the council.", -2),
			]),
			"w3": B.talk("I'm afraid the last page is a test, and I'll answer it wrong and they'll send me home. I've never failed a test. I don't know how to start.", [
				B.listen("l1", "hold", "Then start with the first line. You don't have to finish tonight."),
				B.listen("l2", "hold", "Failing a form isn't the same as failing the job. Let's read it."),
				B.witty("r1", "c1", "Don't be dramatic. It's a form, not a funeral."),
				B.witty("r2", "c2", "So you're a worrier with a lamp. That's your whole personality.", -2),
			]),
			"hold": B.talk("Corin folds the contract in thirds, then unfolds it, smoothing each crease with his thumb.", [
				B.listen("l1", "w3", "No rush. Smooth it as long as you need."),
				B.listen("l2", "w3", "Take a sip first. The tea's still hot."),
				B.witty("r1", "c1", "You can't fold a contract forever. Stop fidgeting."),
				B.witty("r2", "c2", "Are you going to read it, or perform reading it?"),
			]),
			"c1": B.talk("I've been polite for twenty minutes. Don't spoil it.", [
				B.listen("l1", "w2", "Fair. Polite is hard work at this hour. Let's try again."),
				B.listen("l2", "hold", "Then I'll stop, and you can keep your politeness."),
				B.witty("r1", "c2", "Then go back to watching your lamp."),
				B.witty("r2", "c2", "Polite? That's a generous word for what you've been doing.", -2),
			]),
			"c2": B.talk("Right. I'll finish my tea and go and check the lamp again.", [
				B.listen("l1", "hold", "Sorry, I was short. Stay and look at the form with me."),
				B.listen("l2", "w2", "You're right, I got ahead of you. Start with page one."),
				B.witty("r1", "c1", "Go on, check the lamp. I'll be checking the clock."),
				B.witty("r2", "c2", "Then check it twice. It's a thorough sort of night.", -2),
			]),
			"reveal": B.end("I'm frightened the test is whether I still belong here. I'd rather be told plainly than marked from behind a desk.", "revealed", "Afraid the new contract will judge him unfit after twenty-six years of work."),
			"storm": B.end("Then I'll walk the lamp round myself. Goodnight.", "stormed", "Walked out, sure the new contract was a verdict."),
			"leave": B.end("I'll take my tea and go and check the lamp.", "left", "Left to check the lamp, the contract unsigned."),
		}, {
			"stormed": "open_after_storm",
			"revealed": "open_after_reveal",
		}, {
			"open_after_storm": B.talk("You walked out last time. I'll say it plainly so we don't waste the lamp: I'm not here to argue.", [
				B.listen("l1", "w1", "Thanks for coming back. What's the contract asking?"),
				B.listen("l2", "w1", "Last time was my fault. I'm sorry I was sharp."),
				B.witty("r1", "c1", "Then argue, if you must. I'm not interested."),
				B.witty("r2", "c2", "I'd rather you didn't come back at all, then.", -2),
			]),
			"open_after_reveal": B.talk("You said something true last time. I've been thinking about the lamp since.", [
				B.listen("l1", "w1", "What did you decide about the contract?"),
				B.listen("l2", "w1", "I'm glad you came back. Tell me the next line."),
				B.witty("r1", "c1", "Then you've got over it. Good. Now go away."),
				B.witty("r2", "c2", "Last time was a cheap trick, then, was it?", -2),
			]),
		}),
		"harlan": B.guest("Harlan Voss", "Regular at the end of the counter, checks everything", "regular", -1, 5, {
			"open": B.talk("This tea is weaker than Monday's. You've changed the leaves. Don't deny it.", [
				B.listen("l1", "w1", "You may be right. Tell me what tasted different."),
				B.listen("l2", "w1", "You've a good nose for it. What was it like on Monday?"),
				B.witty("r1", "c1", "I haven't changed a thing. Your palate's been sulking since Easter."),
				B.witty("r2", "c2", "Then take your complaints to the supplier and leave my tea alone.", -2),
			]),
			"w1": B.talk("Everything's slipping. The buses are late, the council wants a form for a bench, and nobody checks whether the bench is needed.", [
				B.listen("l1", "w2", "What was your job, the checking part?"),
				B.listen("l2", "w2", "Sounds like you've had a lot of forms to chase this year."),
				B.witty("r1", "c1", "Maybe nobody checks because there's nothing to check, Harlan."),
				B.witty("r2", "c2", "Then go and check the bench yourself. It's free entertainment.", -2),
			]),
			"w2": B.talk("Quality control at the cable works, thirty years. I was the one who said no. They've put a machine on the line that says yes.", [
				B.listen("l1", "w3", "A machine doesn't know when something's wrong. You did."),
				B.listen("l2", "w3", "So what do you do with your mornings now?"),
				B.witty("r1", "c1", "Machines are cheaper, and they don't complain about the tea."),
				B.witty("r2", "c2", "Then you're just a grumpy man on a stool, like the rest of us."),
			]),
			"w3": B.talk("Mornings are the worst. I wake up ready to check something, and there's nothing, so I come here and check your tea.", [
				B.listen("l1", "hold", "Then check away. I'd rather you checked my tea than sat at home."),
				B.listen("l2", "hold", "You notice things, Harlan. That counts for something."),
				B.witty("r1", "c1", "Then your mornings are full of complaints. Lovely."),
				B.witty("r2", "c2", "Honestly, that's the saddest thing you've said all night.", -2),
			]),
			"hold": B.talk("Harlan sets his cup on the saucer with a click that is almost an apology.", [
				B.listen("l1", "w3", "No hurry. I'll wait while you decide what to say."),
				B.listen("l2", "w3", "Take a sip. It's the new leaves. You can check them."),
				B.witty("r1", "c1", "You'll get no more of my tea if you keep doing that."),
				B.witty("r2", "c2", "Go on, then. Say what you're thinking."),
			]),
			"c1": B.talk("Don't patronise me. I've been a customer here longer than you've been serving.", [
				B.listen("l1", "w2", "Fair. You've been coming a long time. What's changed since then?"),
				B.listen("l2", "hold", "Then I'll stop talking and let you have the last word."),
				B.witty("r1", "c2", "Then find a new stool and a new tea stall, Harlan."),
				B.witty("r2", "c2", "I'll patronise you all I like. It's a free country and a cold night.", -2),
			]),
			"c2": B.talk("Right. I've paid for this seat, and I'll sit in it.", [
				B.listen("l1", "hold", "You have. And you're welcome. I'm sorry I snapped."),
				B.listen("l2", "w2", "Let's start again. What bothers you most tonight?"),
				B.witty("r1", "c1", "You've paid for a weak cup and you're still complaining."),
				B.witty("r2", "c2", "Then pay for the next one somewhere else.", -2),
			]),
			"reveal": B.end("The checking was who I was. Nobody needs me to say no now, and I don't know what I'm for.", "revealed", "Afraid nobody needs his checking any more; the job was who he was."),
			"storm": B.end("Fine. I'll have it cold, and I'll tell everyone.", "stormed", "Stormed off, sure the tea was the problem."),
			"leave": B.end("I'm going home. Don't change the leaves.", "left", "Left, still checking the tea."),
		}, {
			"stormed": "open_after_storm",
			"revealed": "open_after_reveal",
		}, {
			"open_after_storm": B.talk("You chased me off last time. Don't think I've forgotten the tea, or the bench.", [
				B.listen("l1", "w1", "I was wrong to snap. Tell me what I should have noticed."),
				B.listen("l2", "w1", "Fair, that was rude. What do you want to say about the tea?"),
				B.witty("r1", "c1", "Then keep brooding. It suits you."),
				B.witty("r2", "c2", "Then go and sulk somewhere that smells of cable grease.", -2),
			]),
			"open_after_reveal": B.talk("You told me about the checking last time. I've been thinking about that more than I'd like.", [
				B.listen("l1", "w2", "What did you check, before the machines came?"),
				B.listen("l2", "w2", "I'm glad you said it. Tell me the rest."),
				B.witty("r1", "c1", "Then forget it. It's only a tea stall."),
				B.witty("r2", "c2", "Then stop bringing your job to my counter.", -2),
			]),
		}),
	}
