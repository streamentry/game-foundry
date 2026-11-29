extends RefCounted
## Dialogue data only. Rules live in guest_rules.gd.
##
## Each guest is a small graph of nodes. Every conversational node has four replies:
## two "listen" replies (positive shift to openness) and two "react" replies (negative shift).
## Ending nodes ("reveal", "storm", "leave") finish the visit and carry a ledger line.

const IDS: Array = ["tomas", "ines", "dev", "harlan", "bea"]
const GROUP_ORDER: Array = ["friend", "stranger", "regular"]
const TEA_NOTES: Array = [
    "You pour a cup for them without a word. Steam rises between you.",
    "The pot goes back on the stove. Nobody is rushing tonight.",
    "A quiet beat passes. The lantern flickers and settles.",
    "You top up the cup and leave the spoon where it is.",
]

const GUESTS: Dictionary = {
    "tomas": {
        "name": "Tomas",
        "role": "Old friend, just off the night depot shift",
        "group": "friend",
        "start": 0,
        "threshold": 3,
        "nodes": {
            "open": {"says": "Evening. Two sugars, and no lecture about my teeth. I've had a shift.", "options": [
                {"id": "l1", "kind": "listen", "shift": 1, "next": "w1", "text": "Sit down. Tell me about the shift."},
                {"id": "l2", "kind": "listen", "shift": 1, "next": "w1", "text": "Sugar's in. What kind of night was it?"},
                {"id": "r1", "kind": "react", "shift": -1, "next": "c1", "text": "Sugar? You'd sweeten a wet bin bag if it came with a biscuit."},
                {"id": "r2", "kind": "react", "shift": -2, "next": "c2", "text": "You look like you lost an argument with a parking meter."},
            ]},
            "w1": {"says": "Same as ever, except they moved me to nights. Nobody rings me on a Tuesday now.", "options": [
                {"id": "l1", "kind": "listen", "shift": 1, "next": "w2", "text": "Who used to ring you on a Tuesday?"},
                {"id": "l2", "kind": "listen", "shift": 1, "next": "w2", "text": "That's a long stretch of quiet. I'm sorry, Tomas."},
                {"id": "r1", "kind": "react", "shift": -1, "next": "c1", "text": "Nobody rings a man who moans down the phone for forty minutes."},
                {"id": "r2", "kind": "react", "shift": -2, "next": "c2", "text": "Then get a hobby. Or a louder friend."},
            ]},
            "w2": {"says": "The lads, mostly. We had a Thursday rule. Then the rule went quiet, and so did I.", "options": [
                {"id": "l1", "kind": "listen", "shift": 1, "next": "w3", "text": "What was the Thursday rule?"},
                {"id": "l2", "kind": "listen", "shift": 1, "next": "w3", "text": "Then bring it back. This Thursday, after your shift."},
                {"id": "r1", "kind": "react", "shift": -1, "next": "c1", "text": "Rules are for people with nothing better to do on a Thursday."},
                {"id": "r2", "kind": "react", "shift": -1, "next": "c2", "text": "So you went quiet first. Don't blame the lads for that."},
            ]},
            "w3": {"says": "It was a pint and a bad crossword. I didn't think it mattered until it stopped.", "options": [
                {"id": "l1", "kind": "listen", "shift": 1, "next": "hold", "text": "It mattered to me too. I noticed the gap."},
                {"id": "l2", "kind": "listen", "shift": 1, "next": "hold", "text": "Pour yourself a cup. Let's sit here a minute."},
                {"id": "r1", "kind": "react", "shift": -1, "next": "c1", "text": "Then why are you telling a tea seller about it at midnight?"},
                {"id": "r2", "kind": "react", "shift": -2, "next": "c2", "text": "Crosswords. Lovely. Do you want a medal?"},
            ]},
            "hold": {"says": "Neither of you says anything for a moment. The kettle ticks as it cools.", "options": [
                {"id": "l1", "kind": "listen", "shift": 1, "next": "w3", "text": "Take your time. I'm not going anywhere."},
                {"id": "l2", "kind": "listen", "shift": 1, "next": "w3", "text": "No need to fill the quiet. Drink your tea."},
                {"id": "r1", "kind": "react", "shift": -1, "next": "c1", "text": "Are you going to talk, or sulk into your sugar?"},
                {"id": "r2", "kind": "react", "shift": -1, "next": "c2", "text": "Right. I'll go, then, and you can sulk on your own."},
            ]},
            "c1": {"says": "Don't do that. You know what I'm like at the end of a shift, and you're not helping.", "options": [
                {"id": "l1", "kind": "listen", "shift": 1, "next": "w2", "text": "Fair. I'm tired too. Let's start again."},
                {"id": "l2", "kind": "listen", "shift": 1, "next": "hold", "text": "Okay. I'll stop talking for a bit."},
                {"id": "r1", "kind": "react", "shift": -1, "next": "c2", "text": "Then don't come round here looking for sympathy."},
                {"id": "r2", "kind": "react", "shift": -2, "next": "c2", "text": "You're a hard man to be kind to, Tomas."},
            ]},
            "c2": {"says": "Right. Brilliant. That's me told, then.", "options": [
                {"id": "l1", "kind": "listen", "shift": 1, "next": "hold", "text": "I didn't mean it like that. Sorry."},
                {"id": "l2", "kind": "listen", "shift": 1, "next": "w2", "text": "You're right, I've been short with you too. Let's reset."},
                {"id": "r1", "kind": "react", "shift": -1, "next": "c1", "text": "You're not much fun when you're bristling either."},
                {"id": "r2", "kind": "react", "shift": -2, "next": "c2", "text": "Then sulk on, mate. The tea's going cold."},
            ]},
            "reveal": {"says": "Truth is, I'm scared the Thursday was the only thing keeping us friends. And I think I'm the one who let it slip.", "ending": "revealed", "ledger": "Afraid the friendship only lasted on a habit, and that he let the habit go."},
            "storm": {"says": "Right. Tea's on me, then. I'll see myself out.", "ending": "stormed", "ledger": "Walked out after a sharp word about the crossword."},
            "leave": {"says": "I'd better get going. Cheers for the tea.", "ending": "left", "ledger": "Left quietly, still a bit short with the tea seller."},
        },
    },
    "ines": {
        "name": "Ines Okafor",
        "role": "Retired bus driver, stops by on the way home",
        "group": "stranger",
        "start": 0,
        "threshold": 5,
        "nodes": {
            "open": {"says": "Your tea is lukewarm and your prices are a scandal. Why are you still open at this hour?", "options": [
                {"id": "l1", "kind": "listen", "shift": 1, "next": "w1", "text": "Pull up a stool. You don't have to buy anything."},
                {"id": "l2", "kind": "listen", "shift": 2, "next": "w1", "text": "You're right about the price. What brought you out tonight?"},
                {"id": "r1", "kind": "react", "shift": -1, "next": "c1", "text": "Then take your scandal somewhere cheaper, madam."},
                {"id": "r2", "kind": "react", "shift": -2, "next": "c2", "text": "Cold tea for a cold face. Suits you, I think."},
            ]},
            "w1": {"says": "Thirty-one years on the night route. Nobody asks a driver why she's out at this hour.", "options": [
                {"id": "l1", "kind": "listen", "shift": 1, "next": "w2", "text": "What was the night route like?"},
                {"id": "l2", "kind": "listen", "shift": 1, "next": "w2", "text": "Thirty-one years is a long time to keep an eye on strangers."},
                {"id": "r1", "kind": "react", "shift": -1, "next": "c1", "text": "I'd have thought a driver would have better manners."},
                {"id": "r2", "kind": "react", "shift": -2, "next": "c2", "text": "Then you've had thirty-one years to get sour, and you've made the most of them."},
            ]},
            "w2": {"says": "Mostly quiet. Then there's my sister. We had words at Sunday lunch, and she hasn't rung since.", "options": [
                {"id": "l1", "kind": "listen", "shift": 1, "next": "w3", "text": "What were the words about?"},
                {"id": "l2", "kind": "listen", "shift": 2, "next": "w3", "text": "That's a heavy thing to carry around in your coat."},
                {"id": "r1", "kind": "react", "shift": -1, "next": "c1", "text": "Then ring her and say sorry. It isn't complicated."},
                {"id": "r2", "kind": "react", "shift": -1, "next": "c2", "text": "Sounds like she's the one with sense, then."},
            ]},
            "w3": {"says": "I told her she was always the soft one, the one who needed rescuing. I said it to win. I'd like her to hear that I didn't mean it.", "options": [
                {"id": "l1", "kind": "listen", "shift": 1, "next": "hold", "text": "That's hard to say out loud. You've already started."},
                {"id": "l2", "kind": "listen", "shift": 1, "next": "hold", "text": "Would she listen if you said it straight, with no argument?"},
                {"id": "r1", "kind": "react", "shift": -1, "next": "c1", "text": "Then say it to her, not to a tea seller."},
                {"id": "r2", "kind": "react", "shift": -2, "next": "c2", "text": "Well, she isn't wrong about you, is she?"},
            ]},
            "hold": {"says": "Ines turns her cup a quarter turn on the counter and doesn't look up.", "options": [
                {"id": "l1", "kind": "listen", "shift": 1, "next": "w3", "text": "Take your time. The stall stays open till two."},
                {"id": "l2", "kind": "listen", "shift": 1, "next": "w3", "text": "I'll top that up while you think it over."},
                {"id": "r1", "kind": "react", "shift": -1, "next": "c1", "text": "Are you going to say something, or just stare at my counter?"},
                {"id": "r2", "kind": "react", "shift": -1, "next": "c2", "text": "If you're done, the door is behind you."},
            ]},
            "c1": {"says": "Don't lecture me. I've had lectures from better people than you.", "options": [
                {"id": "l1", "kind": "listen", "shift": 1, "next": "w2", "text": "Fair. I'll stop lecturing. Start wherever you like."},
                {"id": "l2", "kind": "listen", "shift": 1, "next": "hold", "text": "Then I'll keep quiet and let you be cross."},
                {"id": "r1", "kind": "react", "shift": -1, "next": "c2", "text": "Then keep your opinions to yourself and your tea in the pot."},
                {"id": "r2", "kind": "react", "shift": -2, "next": "c2", "text": "You sell tea like it's a crime, so yes, I'm cross."},
            ]},
            "c2": {"says": "Right. That's enough of your service.", "options": [
                {"id": "l1", "kind": "listen", "shift": 1, "next": "hold", "text": "Sorry. That came out sharper than I meant."},
                {"id": "l2", "kind": "listen", "shift": 1, "next": "w2", "text": "Okay. Let's talk about something other than prices."},
                {"id": "r1", "kind": "react", "shift": -1, "next": "c1", "text": "Enough? You've had a cup and a free seat."},
                {"id": "r2", "kind": "react", "shift": -2, "next": "c2", "text": "Then keep the seat warm for the next one who wants it."},
            ]},
            "reveal": {"says": "I think she's given up on me. Winning that argument was the cheapest thing I've ever done, and it's cost me my sister.", "ending": "revealed", "ledger": "Afraid her sister has given up on her, after winning an argument at Sunday lunch."},
            "storm": {"says": "Then I'll take my cold tea somewhere else.", "ending": "stormed", "ledger": "Walked out over the prices and a sharp word."},
            "leave": {"says": "I'll finish this, then go. Thanks for the seat.", "ending": "left", "ledger": "Left before saying much; the sister stayed unspoken."},
        },
    },
    "dev": {
        "name": "Dev Malhotra",
        "role": "Student, late for a train and sure nobody understands",
        "group": "stranger",
        "start": 0,
        "threshold": 5,
        "nodes": {
            "open": {"says": "Quick one. Do you do anything without sugar, or is this stall just selling guilt?", "options": [
                {"id": "l1", "kind": "listen", "shift": 1, "next": "w1", "text": "Tell me what you're after. The next train isn't for ten minutes."},
                {"id": "l2", "kind": "listen", "shift": 2, "next": "w1", "text": "There's an unsugared pot on the board. What are you rushing to?"},
                {"id": "r1", "kind": "react", "shift": -1, "next": "c1", "text": "Guilt's cheaper than your attitude. Try the bench."},
                {"id": "r2", "kind": "react", "shift": -2, "next": "c2", "text": "You're in a hurry and sneering about it. Pick one."},
            ]},
            "w1": {"says": "I'm not rushing. I'm avoiding a phone call. Dad's expecting my exam results, and I'm pretending the train is the problem.", "options": [
                {"id": "l1", "kind": "listen", "shift": 1, "next": "w2", "text": "What happened in the exam?"},
                {"id": "l2", "kind": "listen", "shift": 1, "next": "w2", "text": "Ah. So the train's a handy excuse."},
                {"id": "r1", "kind": "react", "shift": -1, "next": "c1", "text": "Then you should have invented a better story."},
                {"id": "r2", "kind": "react", "shift": -2, "next": "c2", "text": "So you're late for your own life. Fine."},
            ]},
            "w2": {"says": "I missed the placement by two marks. I keep thinking he'll look at me the way he looks at a crooked wall.", "options": [
                {"id": "l1", "kind": "listen", "shift": 1, "next": "w3", "text": "Two marks is close. What did the marker say?"},
                {"id": "l2", "kind": "listen", "shift": 2, "next": "w3", "text": "That's a lot to carry onto a train."},
                {"id": "r1", "kind": "react", "shift": -1, "next": "c1", "text": "Two marks is nothing. Stop being dramatic about it."},
                {"id": "r2", "kind": "react", "shift": -1, "next": "c2", "text": "Then he's a wall, and you have to live next to it."},
            ]},
            "w3": {"says": "I'd like one of us to say a bad result is allowed. I don't think he has ever said that. I'm not sure I have.", "options": [
                {"id": "l1", "kind": "listen", "shift": 1, "next": "hold", "text": "It's allowed to be a bad result. I'm saying it now."},
                {"id": "l2", "kind": "listen", "shift": 1, "next": "hold", "text": "Maybe ring him after the train, not before."},
                {"id": "r1", "kind": "react", "shift": -1, "next": "c1", "text": "Then say it to yourself and stop making me your audience."},
                {"id": "r2", "kind": "react", "shift": -2, "next": "c2", "text": "Oh good, a speech. Is there a bit where I fix it?"},
            ]},
            "hold": {"says": "Dev stares at the lantern. Somewhere down the road a bus brakes.", "options": [
                {"id": "l1", "kind": "listen", "shift": 1, "next": "w3", "text": "Take a breath. The train can wait one more minute."},
                {"id": "l2", "kind": "listen", "shift": 1, "next": "w3", "text": "Whenever you're ready. No pressure from the tea."},
                {"id": "r1", "kind": "react", "shift": -1, "next": "c1", "text": "You can't stand here all night. You'll miss it anyway."},
                {"id": "r2", "kind": "react", "shift": -1, "next": "c2", "text": "Staring at a lantern won't make the phone ring."},
            ]},
            "c1": {"says": "You're not my counsellor. Leave it.", "options": [
                {"id": "l1", "kind": "listen", "shift": 1, "next": "w2", "text": "Fair enough. What's the one thing you'd want him to know?"},
                {"id": "l2", "kind": "listen", "shift": 1, "next": "hold", "text": "Then I'll stop talking. Your tea's ready when you are."},
                {"id": "r1", "kind": "react", "shift": -1, "next": "c2", "text": "Then get off my stall and go and fail somewhere else."},
                {"id": "r2", "kind": "react", "shift": -2, "next": "c2", "text": "A bit rich, from someone who can't even order a tea."},
            ]},
            "c2": {"says": "Are you serious? Forget it. I'm off.", "options": [
                {"id": "l1", "kind": "listen", "shift": 1, "next": "hold", "text": "Okay. Sorry. I got that wrong."},
                {"id": "l2", "kind": "listen", "shift": 1, "next": "w2", "text": "Hang on. Tell me the marks again. I'll listen this time."},
                {"id": "r1", "kind": "react", "shift": -1, "next": "c1", "text": "Off where? You'll miss the only train for twenty minutes."},
                {"id": "r2", "kind": "react", "shift": -2, "next": "c2", "text": "Good. Go on, then."},
            ]},
            "reveal": {"says": "I'm frightened he'll decide I'm not the son he expected. I'm frightened that's already true.", "ending": "revealed", "ledger": "Afraid his father has already decided he isn't the son he expected."},
            "storm": {"says": "Forget the tea. I'll find a bench.", "ending": "stormed", "ledger": "Stormed off, late for a train he said he didn't want."},
            "leave": {"says": "The train's here. Thanks, I suppose.", "ending": "left", "ledger": "Left for the train, half-said."},
        },
    },
    "harlan": {
        "name": "Harlan Voss",
        "role": "Regular at the end of the counter, checks everything",
        "group": "regular",
        "start": -1,
        "threshold": 5,
        "nodes": {
            "open": {"says": "This tea is weaker than Monday's. You've changed the leaves. Don't deny it.", "options": [
                {"id": "l1", "kind": "listen", "shift": 1, "next": "w1", "text": "You may be right. Tell me what tasted different."},
                {"id": "l2", "kind": "listen", "shift": 2, "next": "w1", "text": "You've a good nose for it. What was it like on Monday?"},
                {"id": "r1", "kind": "react", "shift": -1, "next": "c1", "text": "I haven't changed a thing. Your palate's been sulking since Easter."},
                {"id": "r2", "kind": "react", "shift": -2, "next": "c2", "text": "Then take your complaints to the supplier and leave my tea alone."},
            ]},
            "w1": {"says": "Everything's slipping. The buses are late, the council wants a form for a bench, and nobody checks whether the bench is needed.", "options": [
                {"id": "l1", "kind": "listen", "shift": 1, "next": "w2", "text": "What was your job, the checking part?"},
                {"id": "l2", "kind": "listen", "shift": 1, "next": "w2", "text": "Sounds like you've had a lot of forms to chase this year."},
                {"id": "r1", "kind": "react", "shift": -1, "next": "c1", "text": "Maybe nobody checks because there's nothing to check, Harlan."},
                {"id": "r2", "kind": "react", "shift": -2, "next": "c2", "text": "Then go and check the bench yourself. It's free entertainment."},
            ]},
            "w2": {"says": "Quality control at the cable works, thirty years. I was the one who said no. They've put a machine on the line that says yes.", "options": [
                {"id": "l1", "kind": "listen", "shift": 1, "next": "w3", "text": "A machine doesn't know when something's wrong. You did."},
                {"id": "l2", "kind": "listen", "shift": 1, "next": "w3", "text": "So what do you do with your mornings now?"},
                {"id": "r1", "kind": "react", "shift": -1, "next": "c1", "text": "Machines are cheaper, and they don't complain about the tea."},
                {"id": "r2", "kind": "react", "shift": -1, "next": "c2", "text": "Then you're just a grumpy man on a stool, like the rest of us."},
            ]},
            "w3": {"says": "Mornings are the worst. I wake up ready to check something, and there's nothing, so I come here and check your tea.", "options": [
                {"id": "l1", "kind": "listen", "shift": 1, "next": "hold", "text": "Then check away. I'd rather you checked my tea than sat at home."},
                {"id": "l2", "kind": "listen", "shift": 1, "next": "hold", "text": "You notice things, Harlan. That counts for something."},
                {"id": "r1", "kind": "react", "shift": -1, "next": "c1", "text": "Then your mornings are full of complaints. Lovely."},
                {"id": "r2", "kind": "react", "shift": -2, "next": "c2", "text": "Honestly, that's the saddest thing you've said all night."},
            ]},
            "hold": {"says": "Harlan sets his cup on the saucer with a click that is almost an apology.", "options": [
                {"id": "l1", "kind": "listen", "shift": 1, "next": "w3", "text": "No hurry. I'll wait while you decide what to say."},
                {"id": "l2", "kind": "listen", "shift": 1, "next": "w3", "text": "Take a sip. It's the new leaves. You can check them."},
                {"id": "r1", "kind": "react", "shift": -1, "next": "c1", "text": "You'll get no more of my tea if you keep doing that."},
                {"id": "r2", "kind": "react", "shift": -1, "next": "c2", "text": "Go on, then. Say what you're thinking."},
            ]},
            "c1": {"says": "Don't patronise me. I've been a customer here longer than you've been serving.", "options": [
                {"id": "l1", "kind": "listen", "shift": 1, "next": "w2", "text": "Fair. You've been coming a long time. What's changed since then?"},
                {"id": "l2", "kind": "listen", "shift": 1, "next": "hold", "text": "Then I'll stop talking and let you have the last word."},
                {"id": "r1", "kind": "react", "shift": -1, "next": "c2", "text": "Then find a new stool and a new tea stall, Harlan."},
                {"id": "r2", "kind": "react", "shift": -2, "next": "c2", "text": "I'll patronise you all I like. It's a free country and a cold night."},
            ]},
            "c2": {"says": "Right. I've paid for this seat, and I'll sit in it.", "options": [
                {"id": "l1", "kind": "listen", "shift": 1, "next": "hold", "text": "You have. And you're welcome. I'm sorry I snapped."},
                {"id": "l2", "kind": "listen", "shift": 1, "next": "w2", "text": "Let's start again. What bothers you most tonight?"},
                {"id": "r1", "kind": "react", "shift": -1, "next": "c1", "text": "You've paid for a weak cup and you're still complaining."},
                {"id": "r2", "kind": "react", "shift": -2, "next": "c2", "text": "Then pay for the next one somewhere else."},
            ]},
            "reveal": {"says": "The checking was who I was. Nobody needs me to say no now, and I don't know what I'm for.", "ending": "revealed", "ledger": "Afraid nobody needs his checking any more; the job was who he was."},
            "storm": {"says": "Fine. I'll have it cold, and I'll tell everyone.", "ending": "stormed", "ledger": "Stormed off, sure the tea was the problem."},
            "leave": {"says": "I'm going home. Don't change the leaves.", "ending": "left", "ledger": "Left, still checking the tea."},
        },
    },
    "bea": {
        "name": "Bea Lindqvist",
        "role": "Regular, runs the bookshop round the corner, sharp tongue",
        "group": "regular",
        "start": 0,
        "threshold": 5,
        "nodes": {
            "open": {"says": "You've put too much lemon in this. Did your mother teach you nothing, or did you skip that lesson?", "options": [
                {"id": "l1", "kind": "listen", "shift": 1, "next": "w1", "text": "Tell me how it should be. I'd rather learn from you."},
                {"id": "l2", "kind": "listen", "shift": 2, "next": "w1", "text": "Then tell me what your family taught you first."},
                {"id": "r1", "kind": "react", "shift": -1, "next": "c1", "text": "My mother taught me to mind my own business. You should try it."},
                {"id": "r2", "kind": "react", "shift": -2, "next": "c2", "text": "Lemon's a matter of taste, and yours went out with the last century."},
            ]},
            "w1": {"says": "My husband made it my way. Half a lemon and a pinch of something you won't guess. I'd like someone to know it isn't just lemon.", "options": [
                {"id": "l1", "kind": "listen", "shift": 1, "next": "w2", "text": "What's the pinch? You can tell me."},
                {"id": "l2", "kind": "listen", "shift": 1, "next": "w2", "text": "That sounds like a recipe worth passing on."},
                {"id": "r1", "kind": "react", "shift": -1, "next": "c1", "text": "Then he made it wrong. Nobody has a secret ingredient any more."},
                {"id": "r2", "kind": "react", "shift": -2, "next": "c2", "text": "Half a lemon. Lovely. Maybe he should have run a stall."},
            ]},
            "w2": {"says": "Cardamom. Nobody else in my family bothers. My children want it on their phones, and I won't hand a recipe to a screen.", "options": [
                {"id": "l1", "kind": "listen", "shift": 1, "next": "w3", "text": "Could you write it down with them, at your kitchen table?"},
                {"id": "l2", "kind": "listen", "shift": 2, "next": "w3", "text": "That's a lot of recipe for one person to be holding."},
                {"id": "r1", "kind": "react", "shift": -1, "next": "c1", "text": "Then give them the phone and stop being precious about the cardamom."},
                {"id": "r2", "kind": "react", "shift": -1, "next": "c2", "text": "Your children don't want a recipe. They want you to ring them back."},
            ]},
            "w3": {"says": "When I'm gone, the tea goes with me, and nobody will know it ever had a second ingredient.", "options": [
                {"id": "l1", "kind": "listen", "shift": 1, "next": "hold", "text": "Then teach me the pinch. I'll get it wrong, and you can shout at me."},
                {"id": "l2", "kind": "listen", "shift": 1, "next": "hold", "text": "I'll remember it. Tell me again so I get it right."},
                {"id": "r1", "kind": "react", "shift": -1, "next": "c1", "text": "Don't be morbid over a cup of tea. It's a bit much."},
                {"id": "r2", "kind": "react", "shift": -2, "next": "c2", "text": "Oh, now we're at the dramatics. Pass the sugar, then."},
            ]},
            "hold": {"says": "Bea looks at the teapot as if it has let her down, and then, slowly, it hasn't.", "options": [
                {"id": "l1", "kind": "listen", "shift": 1, "next": "w3", "text": "Take your time. I can wait until the pot is properly warm."},
                {"id": "l2", "kind": "listen", "shift": 1, "next": "w3", "text": "No hurry. There's no queue behind you tonight."},
                {"id": "r1", "kind": "react", "shift": -1, "next": "c1", "text": "Are you going to say something useful, or stare at the pot?"},
                {"id": "r2", "kind": "react", "shift": -1, "next": "c2", "text": "Don't expect a tip if you keep staring at me like that."},
            ]},
            "c1": {"says": "Mind your own tea. I've been drinking it since before you were born, dear.", "options": [
                {"id": "l1", "kind": "listen", "shift": 1, "next": "w2", "text": "Fair. You know this better than me. What's the secret?"},
                {"id": "l2", "kind": "listen", "shift": 1, "next": "hold", "text": "Then I'll leave the tea alone and let you have your say."},
                {"id": "r1", "kind": "react", "shift": -1, "next": "c2", "text": "Being sure of yourself doesn't make you right about lemons, Bea."},
                {"id": "r2", "kind": "react", "shift": -2, "next": "c2", "text": "You talk like someone who has never made tea for a whole family."},
            ]},
            "c2": {"says": "Well. That's the thanks I get for forty years of tea.", "options": [
                {"id": "l1", "kind": "listen", "shift": 1, "next": "hold", "text": "I'm sorry. I was rude about the lemon. The tea's lovely, honestly."},
                {"id": "l2", "kind": "listen", "shift": 1, "next": "w2", "text": "Forty years is a lot of tea. What was it like at the start?"},
                {"id": "r1", "kind": "react", "shift": -1, "next": "c1", "text": "Lovely? You're only saying that because you want a tip."},
                {"id": "r2", "kind": "react", "shift": -2, "next": "c2", "text": "Then drink up and go back to your bookshop, dear."},
            ]},
            "reveal": {"says": "I'm frightened I'm the last one holding this recipe, and nobody will think to ask. Being asked would be enough.", "ending": "revealed", "ledger": "Afraid she is the last to hold a family recipe, and that nobody will ask for it."},
            "storm": {"says": "I'll buy my tea from the supermarket, then. It'll taste of nothing.", "ending": "stormed", "ledger": "Stormed off, insisting the tea tastes of nothing."},
            "leave": {"says": "Well. I've got a book to sell. Mind the lemon next time.", "ending": "left", "ledger": "Left with a dry remark about the lemon."},
        },
    },
}
