extends RefCounted
## Night three dialogue: the regulars at their most difficult, plus one late stranger.
## Harlan and Bea return on this night (their dialogue is in guests_night1.gd and
## guests_night2.gd); their openers depend on how their earlier visits ended.

const B = preload("res://scripts/guest_builder.gd")


static func build() -> Dictionary:
	return {
		"felix": B.guest("Felix Brandt", "Regular who leaves his bike running and never sits down", "regular", -1, 6, {
			"open": B.talk("I'm not stopping. The bike's on the kerb and the wardens are awake, so make it quick.", [
				B.listen("l1", "w1", "Quick it is. One tea, at the counter. The wardens can wait."),
				B.listen("l2", "w1", "A clear night for a ride, then. Where are you heading?"),
				B.witty("r1", "c1", "Then leave the bike in the road and pay the fine."),
				B.witty("r2", "c2", "Quick? You've been circling this stall for ten minutes.", -2),
			]),
			"w1": B.talk("I do the same loop every night. Stall, bridge, back. Nobody asks where I'm going. I go round because it's easier than arriving.", [
				B.listen("l1", "w2", "Where would you arrive, if you stopped?"),
				B.listen("l2", "w2", "A loop keeps you moving. What's at the end of it?"),
				B.witty("r1", "c1", "Then arrive somewhere, and stop being poetic at my counter."),
				B.witty("r2", "c2", "Arriving is hard, Felix. Thanks for the lecture.", -2),
			]),
			"w2": B.talk("The place I'd arrive is the flat, and there's nothing in it yet. I haven't unpacked since I moved in. Six months of boxes.", [
				B.listen("l1", "w3", "Six months of boxes. What's in the one you're avoiding?"),
				B.listen("l2", "w3", "Six months is a long time to live out of a bag."),
				B.witty("r1", "c1", "Then unpack. Use a knife. It isn't complicated."),
				B.witty("r2", "c2", "Boxes for six months. Is that a personality or a hobby?", -2),
			]),
			"w3": B.talk("The box in the hall says Mum's things. I haven't opened it. I'm not sure I'm allowed to, yet.", [
				B.listen("l1", "hold", "You don't have to open it tonight. Just tell me it's there."),
				B.listen("l2", "hold", "Some boxes take longer than others. That's allowed."),
				B.witty("r1", "c1", "Then leave it in the hall and step over it for another six months."),
				B.witty("r2", "c2", "Mum's things, and you're buying cups instead. Brilliant.", -2),
			]),
			"hold": B.talk("Felix looks at the bike through the window, and then back at the cup he has not picked up.", [
				B.listen("l1", "w3", "Pick it up whenever you like. It's a warm cup."),
				B.listen("l2", "w3", "Take your time. The wardens will be busy with someone else."),
				B.witty("r1", "c1", "You're going to stand there all night, then, are you?"),
				B.witty("r2", "c2", "Pick it up or pay for the bike. Choose.", -2),
			]),
			"c1": B.talk("I'm not standing, I'm circling. There's a difference.", [
				B.listen("l1", "w2", "A difference you can explain to me? Go on, then."),
				B.listen("l2", "hold", "Fair. Circle as slowly as you need."),
				B.witty("r1", "c2", "Then circle somewhere else."),
				B.witty("r2", "c2", "Circling is what people do when they can't decide.", -2),
			]),
			"c2": B.talk("Right. I'll take the bike and the cup somewhere else.", [
				B.listen("l1", "hold", "Take the cup with you. It's on the house, and you're welcome back."),
				B.listen("l2", "w2", "Don't go. Tell me where the bike was meant to take you."),
				B.witty("r1", "c1", "Somewhere else? You barely sit here anyway."),
				B.witty("r2", "c2", "Then leave the wardens a note. They'll enjoy it.", -2),
			]),
			"reveal": B.end("The box is the last thing that feels like her. I'm frightened that once I open it, I'll be left with boxes of nothing.", "revealed", "Afraid to open his mother's box, in case it is the last of her and not enough."),
			"storm": B.end("Fine. The bike's getting clamped anyway.", "stormed", "Stormed off, circling the bridge."),
			"leave": B.end("Bike's free now. Night.", "left", "Left, still circling, the box still shut."),
		}),
		"rosa": B.guest("Rosa Ferreira", "Retired teacher, former school governor, inspects the cups", "regular", 0, 7, {
			"open": B.talk("Your tea is in a cup with a chip. I've reported worse for less. Sit down and let me explain.", [
				B.listen("l1", "w1", "Explain away. I'd rather know what you saw."),
				B.listen("l2", "w1", "A chipped cup. Thank you for telling me. Which one?"),
				B.witty("r1", "c1", "Then go and report it to someone who cares about cups."),
				B.witty("r2", "c2", "Reported? You've got the air of a woman with a clipboard.", -2),
			]),
			"w1": B.talk("I said not yet for thirty years. Parents hated it. Some of them were right to.", [
				B.listen("l1", "w2", "Not yet what? Tell me what you meant."),
				B.listen("l2", "w2", "Thirty years of not yet is a lot of waiting to watch."),
				B.witty("r1", "c1", "Then you were a rotten teacher. Shame about the cups."),
				B.witty("r2", "c2", "Parents hating you is a badge, not a reason to come here.", -2),
			]),
			"w2": B.talk("I said not yet to my son when he asked to move back home. I was right. He hasn't spoken to me since. I can't tell if I'm the one who's wrong.", [
				B.listen("l1", "w3", "Being right and being wrong can happen in the same sentence. What did you say to him?"),
				B.listen("l2", "w3", "That's a hard silence to live in. Has he said why?"),
				B.witty("r1", "c1", "Then ring him and apologise. You know how it goes."),
				B.witty("r2", "c2", "Silence from your son is the least of your worries, I'd guess.", -2),
			]),
			"w3": B.talk("I've written him four letters. None of them say the one thing I keep thinking. I'd like him to know I miss him. Not the rules. Just that.", [
				B.listen("l1", "hold", "Then write that one line, and only that. Keep it short."),
				B.listen("l2", "hold", "Missing him is a plain sentence. You can say it plainly."),
				B.witty("r1", "c1", "So you'll send him a poem instead of an apology? Lovely."),
				B.witty("r2", "c2", "Four letters and still no sentence. Impressive, in its way.", -2),
			]),
			"hold": B.talk("Rosa sets the chipped cup on a paper napkin, very carefully, as if it might be evidence.", [
				B.listen("l1", "w3", "Take your time. The napkin will hold."),
				B.listen("l2", "w3", "No rush. I'll wait while you find the sentence."),
				B.witty("r1", "c1", "Do you want to sit, or do you want to supervise the cup?"),
				B.witty("r2", "c2", "Enough with the napkin. Say what you came to say.", -2),
			]),
			"c1": B.talk("I don't need a lesson from a tea stall. I've had enough of those in my life.", [
				B.listen("l1", "w2", "Fair. Then tell me the bit you haven't put in the letters."),
				B.listen("l2", "hold", "Then I'll stop lecturing you. Drink your tea."),
				B.witty("r1", "c2", "Then go and get a lesson from someone who can afford it."),
				B.witty("r2", "c2", "Lessons from a tea stall? That's the saddest thing I've heard all week.", -2),
			]),
			"c2": B.talk("Well. I'm not going to cry over a chipped cup.", [
				B.listen("l1", "hold", "I didn't mean the cup. I meant you. Sorry."),
				B.listen("l2", "w2", "You're not here for the cup, are you? Tell me about your son."),
				B.witty("r1", "c1", "Crying over a cup is your problem, not mine."),
				B.witty("r2", "c2", "Then don't. Save it for the letters.", -2),
			]),
			"reveal": B.end("I was right about everything except the thing that mattered. He needed me to say I missed him, and I kept saying I was right.", "revealed", "Afraid she was right in her arguments with her son and wrong in the way that counted."),
			"storm": B.end("Then I'll report the cup on my way out.", "stormed", "Stormed off, threatening to report the chipped cup."),
			"leave": B.end("I've got a letter to write. Good night.", "left", "Left with a letter to write and no sentence yet."),
		}),
		"teodor": B.guest("Teodor Lind", "Night-shift worker from the cold store, late bus, very tired", "stranger", 0, 6, {
			"open": B.talk("Tea, black. I'm not here for conversation. The bus only waits so long.", [
				B.listen("l1", "w1", "Tea, black, coming up. The bus can wait while it cools."),
				B.listen("l2", "w1", "A late bus is a long wait. Which way are you going?"),
				B.witty("r1", "c1", "Then don't waste my tea on a conversation you don't want."),
				B.witty("r2", "c2", "Not here for conversation? You're a tea stall's dream customer.", -2),
			]),
			"w1": B.talk("I work nights at the cold store. I'm tired of being cold. I'm not complaining. I'm just tired.", [
				B.listen("l1", "w2", "Apart from the temperature, what's the cold like?"),
				B.listen("l2", "w2", "Tired is a fair word for a night shift."),
				B.witty("r1", "c1", "Then move to the warm store and stop complaining."),
				B.witty("r2", "c2", "You're tired of the cold? Try being tired of your personality.", -2),
			]),
			"w2": B.talk("My brother used to meet me off the late bus. He doesn't any more. He says I'm too much like the cold.", [
				B.listen("l1", "w3", "What does he mean, too much like the cold?"),
				B.listen("l2", "w3", "That's a hard thing for a brother to say. Did you ask him?"),
				B.witty("r1", "c1", "Then he's right, and you're chilly company. Next."),
				B.witty("r2", "c2", "Your brother's got good taste, then. Keep the cold to yourself.", -2),
			]),
			"w3": B.talk("I'm not sure if I'm cold, or if I just stopped saying what I feel. I'd like him to meet me again, if I could find the words.", [
				B.listen("l1", "hold", "Then start with the bus stop. Words come after the first step."),
				B.listen("l2", "hold", "Finding words is harder than being cold. You're doing well."),
				B.witty("r1", "c1", "Then find them, and stop being poetic in my shop."),
				B.witty("r2", "c2", "Words? You haven't used any so far. Looking good.", -2),
			]),
			"hold": B.talk("Teodor holds the cup in both hands, the way people do when they have been outside too long.", [
				B.listen("l1", "w3", "Keep it there. The heat's doing its job."),
				B.listen("l2", "w3", "Take your time. There's a bench here, if you want to sit."),
				B.witty("r1", "c1", "Are you going to say something, or warm up in silence?"),
				B.witty("r2", "c2", "The bus is coming. You'd better decide.", -2),
			]),
			"c1": B.talk("Don't tell me what I'm going to do. I know the timetable.", [
				B.listen("l1", "w2", "Fair. You know the timetable better than I do. Start with your brother."),
				B.listen("l2", "hold", "Then I'll stay quiet. Warm up."),
				B.witty("r1", "c2", "Then keep to your timetable and leave me the cup."),
				B.witty("r2", "c2", "Timetables don't have feelings, Teodor. Good luck to you.", -2),
			]),
			"c2": B.talk("Right. Bus is here. Thank you for the cup.", [
				B.listen("l1", "hold", "Wait. Sit for one minute. The bus can take a minute."),
				B.listen("l2", "w2", "Hang on. Tell me again about your brother, if you like."),
				B.witty("r1", "c1", "Then you've made your bus and missed your point."),
				B.witty("r2", "c2", "Go on, then. Your brother's waiting, presumably.", -2),
			]),
			"reveal": B.end("I'm frightened I've stopped being someone he wants to meet off the bus. That's the cold I mean. I think I did it myself.", "revealed", "Afraid his brother has stopped wanting to meet him, and blames himself for the distance."),
			"storm": B.end("Forget the cup. I'll catch the next one.", "stormed", "Stormed off, still refusing to talk about the brother."),
			"leave": B.end("Bus is here. Thanks.", "left", "Left for the bus, the brother unmentioned except as a cold."),
		}),
		"iris": B.guest("Iris Adeyemi", "Regular who runs the fruit stall by the market and inspects everything", "regular", -1, 6, {
			"open": B.talk("The apples here are soft. You know that, don't you? And the lemon in your tea is from the same crate.", [
				B.listen("l1", "w1", "Tell me what's wrong with the apples. I'll check the crate tomorrow."),
				B.listen("l2", "w1", "You know fruit better than I do. What should I buy?"),
				B.witty("r1", "c1", "Then buy your fruit somewhere else, you inspector."),
				B.witty("r2", "c2", "Crate? You're bruised yourself, love. Sit down.", -2),
			]),
			"w1": B.talk("I've run a stall for twenty years. Every week I get a new crate of problems. My mother's stall lasted fifty years. I'm not sure I'll manage forty.", [
				B.listen("l1", "w2", "What did your mother do that you can't?"),
				B.listen("l2", "w2", "Fifty years is a long shadow for a stall to stand in."),
				B.witty("r1", "c1", "Then your mother had a better crate. Stop comparing."),
				B.witty("r2", "c2", "Mother's stall again. We've heard about your mother.", -2),
			]),
			"w2": B.talk("She never said a word when a customer complained. She gave them a second apple. I say something every time, and I end up arguing.", [
				B.listen("l1", "w3", "A second apple is a clever answer. Why don't you try it?"),
				B.listen("l2", "w3", "Arguing is tiring. What do you want the customer to feel?"),
				B.witty("r1", "c1", "Then give them the apple and stop sulking about it."),
				B.witty("r2", "c2", "Arguing with customers is your hobby, then.", -2),
			]),
			"w3": B.talk("I'm frightened the stall is only the arguing now. If I stop arguing, I don't know what's left of me that people come back for.", [
				B.listen("l1", "hold", "Then come back for the apples, and your jokes. Both are good."),
				B.listen("l2", "hold", "People come back for more than arguments. You know the regulars."),
				B.witty("r1", "c1", "Then argue harder. Maybe they'll notice."),
				B.witty("r2", "c2", "If that's all you've got, the stall's in trouble.", -2),
			]),
			"hold": B.talk("Iris turns an apple over in her hand, checks the bruise, and puts it back in the bowl.", [
				B.listen("l1", "w3", "Keep checking. You've got sharp eyes."),
				B.listen("l2", "w3", "Take your time. The apples will keep."),
				B.witty("r1", "c1", "Are you going to talk, or inspect my tea too?"),
				B.witty("r2", "c2", "You're inspecting my stall again, aren't you?", -2),
			]),
			"c1": B.talk("Don't inspect me. I'm not on the crate.", [
				B.listen("l1", "w2", "Fair. I'm sorry. Tell me about the second apple, then."),
				B.listen("l2", "hold", "Then I'll keep my hands off your apples. Go on."),
				B.witty("r1", "c2", "Then leave your inspection at home."),
				B.witty("r2", "c2", "You're proper touchy for someone who sells bruised fruit.", -2),
			]),
			"c2": B.talk("Right, that's me done. Apples and all.", [
				B.listen("l1", "hold", "I'm sorry. The apples are fine. You're the one I'm worried about."),
				B.listen("l2", "w2", "Wait. Tell me about the second apple again."),
				B.witty("r1", "c1", "Done? You've barely got started, you sour thing."),
				B.witty("r2", "c2", "Go on, then. The apples won't inspect themselves.", -2),
			]),
			"reveal": B.end("I'm frightened the stall will close with me in it, and everyone will remember me as the one who argued with the apples.", "revealed", "Afraid the market stall will be remembered for her arguments, not her work."),
			"storm": B.end("Then I'll buy my tea from the shop by the bus. Let them argue.", "stormed", "Stormed off, insisting the tea was the problem."),
			"leave": B.end("I'm going. Keep the crate on your side.", "left", "Left with a final dig about the crate."),
		}),
	}
