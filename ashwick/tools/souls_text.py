"""The people Ashwick is about. Eight of them come in, one may come back. Any of them can die and the story goes on without them.
Every scene: gap (days after the last), title, text, options [label, what follows, effects]. Effects are TownEvents ones plus warm, hold, toll, flag, wed, tell.
Read LORE_BIBLE.md, "The people it hurts to lose", before touching these."""
def o(l,t,**fx): return dict(label=l,text=t,fx=fx)
def s(gap,title,text,*opts,**k): return dict(gap=gap,title=title,text=text,opts=list(opts),**k)
SOULS=dict(
maud=dict(name='Maud Pell',skill='innkeeper',flaw='insomniac',look=1,tint=.08,day=2,at='gate',thing='caller',who='Keeps the gate lamp. Lost a son.',
 hi=["You're late. I kept the plate.","There you are. I had you dead in a ditch.","Wipe your feet. I don't care whose blood it is."],
 come=("The woman at the gate","She is standing where the road comes in, in a man's coat, holding a lamp at arm's length as if it were somebody else's baby. She has been in Ashwick longer than the three of you put together, she says, and nobody has asked her yet, so she will ask you: is there somebody seeing to the gate lamp of a night? Because it was out. She could see it was out from her own window, and she lay there, and she thought, well, Maud."),
 sit=["Maud peels potatoes in one long curl and never looks down. \"He used to wear that on his head,\" she says, of the curl. That is all she says about him for an hour, and it is a good hour.",
  "\"You've your boots on the wrong feet,\" Maud says. You have not. You look anyway, and she laughs until she has to hold the table.",
  "She shows you how to trim a wick so it won't smoke. \"Low and square. It's not to see by. It's so they can see you.\""],
 bark=["I trim it at dusk and I trim it at two. In between I just hold it.","You eat like nobody's going to take it off you. Good.","They always come in from the left. I don't know why. I put the lamp on the left.","My Tam could carry two buckets when he was seven. He'd spill one to carry the other."],
 held=["There was somebody at the fence last night. He knew my name. Well. He knew what he used to call me.","He's cold, he says. He's only cold. What sort of woman leaves a boy on the step because it's dark?","I've moved my chair nearer the gate. It's nothing. It's the draught I like."],
 scenes=[
  s(3,"Two cups","There are two cups out on Maud's table and one of them is full and has a skin on it. She sees you see. She does not move it. \"Ten years,\" she says. \"He was chain boy to a surveyor. Ever so proud. He carried the end of a chain, that's all it was, but you'd think it was the Crown. They went out on the east road on a Tuesday, and the surveyor came in again.\"",
    o("Sit down at the second cup","You drink it. It is stone cold and has been there since morning, and she watches you do it, and something in her shoulders comes down an inch.",warm=10,toll=-6,a=dict(sanity=8)),
    o("Ask what the surveyor said","\"He said he'd turned round to give the boy his sandwich,\" says Maud. She gets up and does something to the fire that the fire did not need.",warm=4,flag='surveyor')),
  s(4,"The stone with nobody under it","She asks you to walk up to the graves with her because of her knees. There is nothing wrong with her knees. The stone is small and she paid for it herself. TAM PELL. AGED 19. DROWNED. \"I don't know that he drowned,\" she says. \"I had to tell the man something. He was stood there with the chisel.\" She buried a box. She put his other boots in it. And that same night, she says, she lit the lamp again, because a stone's a stone, but a mother is allowed.",
    o("\"Do you still think he's coming?\"","\"No,\" says Maud. \"I buried him. I meant it. I went down on my knees in the mud and I meant every word.\" She puts her hand flat on the top of the stone, the way you would on a boy's head. \"The lamp's not thinking. The lamp's just the lamp.\"",warm=8,flag='box',a=dict(sanity=6)),
    o("Say nothing, and stay","It gets dark. You carry the lamp back for her. She lets you, which she has not let anyone do.",warm=12,toll=-4,flag='box'))],
 fate="Maud opened the small door in the gate at ten past two, because he was only cold. The lamp was still burning on the ground outside when the watch came. It had been set down carefully. It had been set on the left.",
 bury=[o("\"She was late for nothing in her life.\"","Somebody laughs, wet and sudden, and then everybody does, and then nobody does.",mood=4),o("\"The lamp stays lit.\"","It is lit that night, and every night, and no one is ever seen to light it.",mood=2,safe=3),o("Say her son's name with hers","You say, Maud Pell, and Tam. It seems to take a very long time to be quiet again.",toll=-8)],
 after={'1':"There is a plate under a cloth on your table. She must have made it before. It is still, very slightly, warm.",'3':"You caught yourself wiping your feet.",'7':"A child asked you who the lamp lady was. Was. You said, ask me tomorrow.",'14':"Your boots were on the right feet all day and nobody said a word about it."},
 letter=("Maud's Shopping List","""candles
candles
salt if there is any
wool, gray, enough for one sleeve (he has only got big, he has not got bigger, he will need the one sleeve let down)

ask the new one if they have a mother

ask it NICE

boots. not for him. for the new one. they come in through that gate every night walking on the sides of their feet and think I can't hear it.

If I am not here the lamp takes the short wick. Low and square. Set it on the left. It isn't to see by.""")),

osie=dict(name='Osie Crane',skill='mapmaker',flaw='nightmares',look=1,tint=.55,day=4,at='square',thing='counter',child=True,who='Eleven years old. Draws what she dreams.',
 hi=["I drew you coming back. I drew it before.","You've got leaves in you.","I counted the lamps and you were the last one."],
 come=("The girl with the charcoal","She came in holding her father's sleeve, not his hand. She is eleven. She does not cry or ask for anything; she looks at the wall of your house for some time, the way another child would look at a cake, and then she asks, very politely, if anybody is using it."),
 sit=["Osie draws your hands. She gives you six fingers on the left and when you say so she counts them, and counts yours, and rubs one out. \"Sorry,\" she says. \"I did the other you.\"",
  "She teaches you a game with stones. The rules are that you may never say what number you are on.",
  "\"Do you want to be in it?\" she asks, and you say yes, and she draws you small, at the edge, with your arms open. You were not sure what you were doing with your arms. Now you know."],
 bark=["If I draw it, it's on the paper. Then it isn't in the room.","Papa's hammering again. He hammers when it's quiet.","I did the well but I did it from underneath. It came out right that way.","There's a man who stands where the lamp stops. He isn't scary. He's just adding up."],
 held=["He says I'm a hard one to do. He keeps getting to me and starting again.","Eleven, eleven, eleven. I'm only saying it. You can say it too.","I don't want to draw today. It's all numbers when I start."],
 scenes=[
  s(3,"The order they go in","She has covered the whole north wall of your house. A tree, then a wave, then a flame, side by side, like a sentence. Under them the well, and on the lid of the well a hand, and coming off the hand little curved lines, the way she draws a noise. \"That's how you do it,\" says Osie. \"You do them in the order the road does. You have to do it nicely or it thinks you're falling in.\"",
    o("\"Do what nicely?\"","She looks at you with real pity. \"Knock,\" she says.",warm=8,flag='order'),
    o("Ask if you may keep it up","You are given permission. You are also given a piece of charcoal, in case you think of anything.",warm=12,toll=-6,flag='order')),
  s(5,"What Osie saw in the square","\"There were forty-one,\" she tells you, not looking up. \"I dream them in a line. And there's always one gap at the end where somebody's stood, and he's got a chain, like for a big dog. And he isn't sad like they are. He's looking the other way.\" She draws the gap. She is very careful about the edges of it. \"He's the only one who's got a shadow,\" she says.",
    o("Tell her it is only a dream","\"I know that,\" says Osie, kindly, to help you.",warm=2,flag='gap'),
    o("Ask which way he is looking","She thinks. She turns the paper upside down, and nods, and hands it to you. He is looking at you.",warm=8,flag='gap',hold=-6))],
 fate="Osie has stopped. She sits where you put her and eats if the spoon is put in her hand. All over the inside of the bunkhouse door, from the floor to as high as she could reach, there is the number eleven.",
 bury=[],after={},letter=("The Back of a Drawing","""I am not supposed to tell because it makes him lose his place

but he does it by hand. he points at you and says it in his head and you feel it in your teeth. And if somebody has been crossed out he goes past. He goes right past. I watched him do it to the boots in Mrs Pells box, he pointed and there was nothing to point at and he just WENT PAST

so I think if everybody was crossed out he would have to go home

but you would have to be crossed out by somebody who was really crying""")),

ansel=dict(name='Ansel Crane',skill='carpenter',flaw='grieving',look=2,tint=.12,day=4,at='workshop',thing='caller',who="Osie's father. A widower, newly.",
 hi=["You're standing. Good. That's all I wanted to know.","Osie's been at the wall since noon. Go and be looked at.","Mended your gate latch. It was fine. I mended it."],
 come=("A man with a door on his back","He has carried it eleven miles, and will not say why, and it is a perfectly ordinary door. Blue. There is a pencil mark up the side of it where somebody has been measured every birthday, and beside each mark a date, in a woman's writing. The writing stops at ten. He leans the door against your wall and asks if there is work."),
 sit=["Ansel planes a board that is already flat. The shavings come up like ribbon. \"Ruthie used to stuff pillows with it,\" he says. It is the first time you have heard the name. He says it as if he were trying a step in the dark.",
  "He lets you hold the other end of things. It turns out that is what you needed, to hold the other end of something.",
  "\"I'm not a talker,\" says Ansel, and then he talks until the candle goes, about joints, and how a good one holds because both halves have had something taken away."],
 bark=["You measure twice because you can't measure after.","I put the hinges on the inside. Think about it.","Osie doesn't look like me. She looks like the back of somebody leaving a room.","It wants a door. Everyone builds walls here. It wants a door."],
 held=["Ruthie always did forget her key.","She's not cross about it. She's just stood out there. You know how they'll just stand there.","I've hung it. The blue one. It's only a frame and a door, out by the fence, it doesn't go anywhere. It's only so she'll know which house."],
 scenes=[
  s(4,"The eleventh mark","It is Osie's birthday tomorrow, and Ansel has been sat in front of the blue door for an hour with a pencil. He can do the mark. It is the writing he can't do. He says it very reasonably. \"It's always been her hand, see. If I do it, then that's the year it changed.\"",
    o("Take the pencil and write it yourself","You make a poor job of the 1s. He looks at it, and looks at it, and says, \"She'd have hated that,\" and has to go outside, and when he comes back in he is all right. He is a bit better than all right.",warm=16,toll=-10,a=dict(sanity=14),hold=-20),
    o("Tell him to let Osie write it","She does it with her tongue out. It says OSIE BY OSIE. He screws the door to the wall that same night so it can't ever be carried anywhere again.",warm=12,mood=3,a=dict(sanity=12),hold=-15)),
  s(5,"What carpenters know","He wants to show you something and it is only the gate. He has you put your palm on it. \"Which side are the hinges?\" he asks. You say. \"Which way's it open?\" You say. \"Then what's it for?\" says Ansel, and he takes your hand down off the wood quite gently, as if it had been hot. \"I've hung four hundred doors. You hang it that way when the thing you're minding is on the inside.\"",
    o("\"Who else have you told?\"","\"You,\" says Ansel. \"I've a girl sleeps forty feet from it.\"",warm=6,flag='gate'),
    o("\"Could you hang it the other way?\"","He is quiet so long you think he has not heard. \"I started to, once,\" he says. \"I'd got one pin out. And every dog in Ashwick sat down.\"",flag='gate',warm=6,fear=4))],
 fate="Ansel took the blue door off the wall in the night, unscrewed it neatly and put the screws in a saucer, and stood it up out past the fence, and knocked. Something let him in. The door was open when you found it, and it is only a door, and you could see the trees through it.",
 bury=[o("\"He held the other end of everything.\"","You hear Osie say, quite clearly, \"Yes.\"",mood=4),o("Bury him with the pencil","She put it in herself. She had sharpened it.",toll=-6),o("Let Osie speak","She says, \"He measured twice.\" Then she goes and stands by you, and holds your sleeve. Not your hand.",mood=2,toll=6)],
 after={'1':"Osie asked where he was. She knew. She was checking whether you would lie.",'3':"There is no hammering. You had not known how much of the quiet was him.",'7':"There is a chair in the workshop with one leg not yet in. The leg is on the bench beside it. It fits. Nobody has fitted it.",'14':"Somebody has made a twelfth mark, months early, very low down. It is about the height of a person sitting on the floor."},
 letter=("A Joint, Drawn Full Size","""Half-lap, cedar. Both sides take the same off or it won't sit.

That's all anybody needs to know about it, Osie. If it's you reading. You will be good at this, you are better than me at looking.

Your mam knocked. I know it wasn't. I want you to know I KNEW it wasn't, I'm not a fool. I only thought, if it's going to go to all the trouble of having her voice, then some of her must be in there for it to get it off.

I'll go and see. I'll be back for breakfast. Don't come out to the fence.

The blue door is yours. Plane the bottom, it sticks in the wet.""")),

thorne=dict(name='Isaac Thorne',skill='bailiff',flaw='proud',look=2,tint=.0,day=7,at='walls',thing='counter',who="Sheriff of a town that isn't there.",
 hi=["Everybody's in. I counted. Then I had somebody else count.","You bleed on the left. You're dropping that shoulder.","Nobody died today. I'm telling you because nobody ever does."],
 come=("The sheriff of Harrow's End","He comes to the gate at noon, in the open, with his hands out from his sides. There is a star on his coat that has been polished so often the name on it is nearly gone. He was sheriff of Harrow's End. It had ninety-one people in it. He tells you that before he tells you his name. He keeps his right hand in his pocket, and it takes you most of a week to understand that it is because of the shaking."),
 sit=["Thorne checks the shutters. You go round with him. He touches each one twice, and at the ninth he says, \"You can go in, you know,\" and you say you know.",
  "\"First winter I had a speech,\" says Thorne. \"Every night I'd stand up and say it. We hold together and we'll see the spring.\" He turns his cup round. \"They'd have followed me anywhere. That was what was wrong with it.\"",
  "His hand is bad tonight. He puts it on the table where you can see it and lets it go. Neither of you remarks on it. You put yours down next to it. Yours isn't so steady either."],
 bark=["You don't have to be brave. You have to be last through the door.","A town's just the people you'd go back for.","Harrow's End had a bandstand. I don't know why it's the bandstand I think about.","They'll look at your face before they look at the trees. So mind your face."],
 held=["Ninety-one. I'd ninety-one, and I get to ninety, and I start again.","There's a fellow at the edge of the lamp keeps a tally same as I do. We've got to nodding.","He showed me his figures. Neat hand. He's got me down already. He's had me down for years."],
 scenes=[
  s(3,"Ninety","He tells it flat, looking at the trees. A bad night, two doors, one lamp. The Aldous place had five in it and the schoolhouse had one, a boy called Ned who was too scared to run. \"So I did the sum,\" says Thorne. \"Anybody would. Five's more.\" He got all five in. \"And he wasn't screaming or anything. He was stood at the window watching me choose. And he put his hand up. Like you would if you'd seen a friend across the street.\"",
    o("\"You did the right thing.\"","\"I know it,\" says Thorne. \"I've known it every single night.\"",warm=6,hold=6,flag='ned'),
    o("\"What was he like?\"","It is a while. \"He could whistle through a blade of grass,\" says Thorne. \"He was awful at it.\" You realise that in all this time nobody had asked him that.",warm=16,toll=-8,hold=-22,a=dict(sanity=14),flag='ned')),
  s(3,"The notebook","It is the ordinary black kind, swollen with damp, held shut with a bootlace. He puts it in your hands and does not quite let go. \"I'm not a clever man. I just write it down. Every way we tried, and what the road did about it.\" He lets go. \"There was one got out,\" says Thorne. \"One. I'd swear to it in front of a judge. I've found his marks in three forests, and he was going the other way.\"",
    o("Take it","The first page says, in capitals, gone over and over until the pencil tore through: IT ISN'T A WALL. IT'S A SUM.",warm=10,flag='note',way='note'),
    o("\"Why give it to me?\"","\"Because I know what I'd do with it,\" says Thorne, \"and I've ninety-one good reasons not to be let.\" The first page says, in capitals: IT ISN'T A WALL. IT'S A SUM.",warm=12,hold=-6,flag='note',way='note'))],
 fate="Thorne went down the well with a rope and a lamp to check the other man's figures. He had folded his coat. He had pinned the star to it, and turned it so that it faced the square. The rope was not cut. It was untied, and it was coiled.",
 bury=[o("\"Ninety-one,\" and then his name","You say, ninety-one, and Isaac Thorne. That makes ninety-two. You hope somebody somewhere has to start again.",mood=3,toll=-6),o("Pin the star on somebody else","You look round at them all looking at your face. You pin it on the wall by the gate, where anybody can take it.",mood=2,safe=4),o("Say nothing. Go and check the shutters","You touch each of them twice. Somewhere about the ninth, you find that you are not alone. Half the town is going round with you.",mood=6,toll=-10)],
 after={'1':"Nobody told you that everybody was in. You lay there. In the end you got up and counted.",'3':"You found him in the way you stood at the gate today.",'7':"There was a cup on the wall where he used to lean. Someone has been putting a cup there.",'14':"Your hand shook. You put it in your pocket."},
 letter=("Last Page of the Notebook","""If it's me that's gone then don't you dare go soft on the shutters.

I never told you all of it. When I'd got the five in, I went back for Ned. I want that written down somewhere. It was too late by then, and I knew it was too late, and I went. I had hold of his hand. And I felt something else have hold of the other one, and it wasn't pulling. It was just holding it. It was counting his fingers.

I let go.

You'll do it too one day. I don't mean you're weak. I mean there's a night with two doors in it, and it's already on its way, and you'll do the sum. Do it quick, and do it right, and then for God's sake ask somebody what the other one was like.""")),

vey=dict(name='Dr Lenora Vey',skill='healer',flaw='bitter',look=1,tint=.62,day=9,at='infirmary',thing='grey',who='The only doctor for however far it is.',
 hi=["Sit. No. There, in the light. Sit.","If it hurts you're alive. If it doesn't, come and see me.","I've set aside a bed. I set one aside every time."],
 come=("A doctor, apparently","She will not come in until she has looked at everybody's tongue. She does it at the gate, in the rain, forty minutes, with a queue. There's a case with her initials on it, and in the case, where the instruments should be, eleven small bottles packed in a child's nightdress. \"They're all full,\" says Dr Vey. \"I'd like it noted that they're all full. I count them every night.\""),
 sit=["She cannot be got to sit down, so you stand. You roll bandages. She tells you that yours are a disgrace, and she uses them first.",
  "\"I used to be funny,\" says Dr Vey. \"Ask anyone. Well, you can't.\" Then after a time she tells you the one about the bishop and the leech, and it is, in fact, extremely funny.",
  "She falls asleep in the middle of a word. You sit very still for two hours with a basin in your lap so as not to clink."],
 bark=["I can do a leg. I can do a fever. I can't do whatever it is that's wrong with the date.","Everyone here has excellent teeth. Think about how old they say they are.","Forty beats a minute. All of them, asleep. The same forty.","Mercy's a word people use when they're tired."],
 held=["A woman's been helping on the ward at night. Gray dress. So quiet. I took her for one of yours.","She's right, you know. We only ever wake them up so that it can happen again.","I counted the bottles. There are ten. I thought: oh, good. I thought it just like that."],
 scenes=[
  s(4,"Forty beats","She has you put two fingers on a sleeping man's wrist, and then on a woman's, and then on your own. She does not say anything until you have understood. \"Everyone. Together. Like feet on a stair,\" she says. \"It isn't their hearts. I've listened. It's under the bed. It's under the floor. Their hearts are only being polite.\"",
    o("\"Is there anyone who doesn't?\"","\"There was,\" says Dr Vey. \"Surveyor's lad, years back, I set his wrist. Ran like a rabbit, that boy's pulse, all on its own. I thought at the time it was a fault.\"",flag='pulse',warm=6),
    o("\"What do you do about it?\"","\"I change the sheets,\" says Dr Vey.",warm=8,toll=-4,flag='pulse')),
  s(5,"The eleventh bottle","You have asked about the nightdress. You did not mean to. She answers as though she were reading it off a chart. A fever, her own, four years old, the last bottle but one. And she had thought, I'll keep one back; because there might be another child. \"There were eleven,\" says Dr Vey. \"I've never had cause to use them. Isn't that good? Nobody's ever been quite sick enough.\"",
    o("\"Use one. Tonight. On somebody it will help.\"","It takes her until morning, and then she does it, and old Harl's leg does not have to come off. She throws the bottle down the well. You both stand there. It is a very long time before it lands.",warm=16,hold=-28,mood=4,a=dict(sanity=16)),
    o("Hold her hand","She allows it. She looks at your hand in hers like something somebody has handed her in a crowd. \"You're frozen,\" she says. \"You never said.\"",warm=14,hold=-14,toll=-8))],
 fate="Dr Vey went round the beds at four in the morning with the ten bottles and a spoon. She was so gentle that no one woke. She sat down in the last chair afterwards and folded her hands, and she looked rested. They all did.",
 bury=[o("\"She changed the sheets.\"","Everyone she ever swore at is here. It takes in the whole town.",mood=4),o("Bury her with the nightdress","It is very small. It weighs nothing. It is the heaviest thing you have ever carried.",toll=4,mood=3),o("Tell them the one about the bishop","You get the ending wrong. It doesn't matter. You hear someone at the back explaining it properly, and crying, and explaining it.",mood=6,toll=-8)],
 after={'1':"Someone had set aside a bed for you. The corners were hers.",'3':"You held your own wrist for a while in the dark. Forty.",'7':"A child has a cough. Everybody looked at the infirmary door, all at the same time, and then looked away.",'14':"You rolled a bandage. It was a disgrace. You kept it."},
 letter=("Case Notes, Final","""Patient: L. Vey. Female, 44, disagreeable.

Presents with: a kind voice. Onset gradual. It began on the ward after the second death and at first said only sensible things, e.g. *you should sit down.*

Examination: the woman in gray casts no shadow, has no pulse, and has never once been in the room when somebody got better. I ought to have noticed that sooner. I would have noticed it in anyone else.

She does not lie. Write that down. Everything she says is true, and she says it at four in the morning.

She said there was a boy who got away and that it was *the cruellest thing she ever saw, he had to be mourned first.* I asked what she meant. She said, *Shall I show you?*

Prognosis: poor.

Whoever has the ward next: they need waking up. Wake them up. Be as rude as you like.""")),

jonah=dict(name='Jonah Reed',skill='fiddler',flaw='drunk',look=0,tint=.1,day=11,at='tavern',thing='grey',who='Plays the fiddle. Badly, then not badly.',
 hi=["There's our wage. Still got both arms! That's two more than I'd bet on.","I've written you a tune. It's mostly running.","Come in, come in, you're letting the dark in."],
 come=("Three strings","You hear him before you see him, which he will tell you is the right way round. He comes out of the fog playing a wedding reel on a fiddle with three strings, soaked to the skin, grinning like a man with a warrant out. He asks where the party is. He looks around at all your faces. \"Oh,\" says Jonah Reed, \"it's one of those,\" and plays louder."),
 sit=["He plays you something with no name and gets it wrong in the same place every time. The fourth time you notice he is doing it on purpose, to see if you'll smile there.",
  "\"I'm not brave,\" says Jonah. \"I'm just very, very loud.\"",
  "He plays till the last person has gone to bed, and after, quietly, facing the wall. \"That's not for them,\" he says. \"There's something under the floor that likes a tune. I don't like to think of anything having to sit down there without one.\""],
 bark=["A song's just a way of making everybody breathe at the same time.","Fourth string broke at a funeral. Never felt right to replace it.","I'll sleep when it's light. I'll sleep when it's light and there's bacon.","You know the well hums? It's a shade flat. It's been driving me up the wall."],
 held=["I can't find the end of this one. It just keeps on being quieter.","She said I could stop. Just that. She said, you can stop now, love. Nobody ever told me that before.","I've taken the strings off. They looked tired."],
 scenes=[
  s(3,"The last good night","He has talked the kitchen out of its fat and the storehouse out of its candles, and at eight o'clock Jonah Reed stands up on a barrel and simply starts. Nobody means to dance. Old Harl means to least of all. And then there is a while, an hour perhaps, when you look round and cannot find one single person who is listening for anything.",
    o("Dance","You are terrible. You are so bad at it that a child gets the hiccups. You will remember this on your deathbed and it will be some use.",warm=12,toll=-22,mood=8,res=dict(food=-4)),
    o("Stand at the door and keep watch","You see it all from there, lit up like something in a shop window. He plays the last one looking straight at you.",warm=10,toll=-10,mood=8,safe=3,res=dict(food=-4))),
  s(4,"The note it hums","\"Five of them,\" says Jonah. He has his ear on the well lid and his backside in the air. \"It goes round, the same five, over and over. I thought it was a pump.\" He sits back on his heels. He has gone rather gray. \"It isn't humming, is it? It's asking. That's how you go up at the end when it's a question.\" He tries to play it. His hands won't. He says you'd want bells for it, not a fiddle. He says you would have to be asked it properly first.",
    o("\"What's the answer?\"","\"The same five back,\" says Jonah. \"It's only manners.\"",flag='five',warm=6),
    o("Pull him away from the well","He comes. He laughs about it. He doesn't sit with his back to it again.",flag='five',warm=8,hold=-10))],
 fate="In the morning the tavern was so tidy. The chairs were up. Jonah was in the corner by the stove with his coat folded under his head and the fiddle in the crook of his arm, and he had stopped, the way she said he could. He was still smiling a little, in the place where he always got it wrong.",
 bury=[o("Everybody sings","Nobody knows all of it. Between you there is one whole song.",mood=8,toll=-10),o("Put the fiddle in with him","The strings are off. You hear it anyway, going down.",mood=3),o("Keep the fiddle","It goes up on the tavern wall. On still nights somebody will swear it is a shade sharp, to spite the well.",mood=5)],
 after={'1':"Somebody started to hum on the way to work and then remembered.",'3':"It is so quiet that you can hear the well.",'7':"A boy has got the fiddle down off its nail. He can do one note. It is the wrong one. Nobody has asked him to stop.",'14':"You were halfway across the square before you knew that you were walking in time."},
 letter=("A Tune, Unfinished","""(Five lines ruled with a fork. The notes are put in like birds.)

FOR WHOEVER'S LEFT TO DANCE TO IT

goes along easy, then up, then you think it's going to come home and it DOESN'T, ha

(here he has crossed out nine different endings)

It's no good. Every end I put on it is the same one. She says that's because there is only the one.

But I played it backward for a joke and do you know, it's a different tune. It starts quiet and ends with everybody in the room.

So play it that way.""")),

bess=dict(name='Bess Orrin',skill='cook',flaw='loud',look=1,tint=.03,day=6,at='kitchen',thing='grey',who='Runs the kitchen. Runs most things.',
 hi=["EAT. Then tell me.","I had them all sat down and I wouldn't let them start.","Is any of that yours? The blood. Well then, there's soup."],
 come=("Somebody shouting about onions","There is a woman in your kitchen you have never seen before, and she is furious with it. She has been here twenty minutes. She has found the flour, two mousetraps and a feud. \"Who,\" says Bess Orrin, to a room full of grown adults who have fought monsters, \"put this away WET?\""),
 sit=["You shell peas. If you go too slowly she takes some of yours without a word, and the two piles come out even.",
  "\"Mam couldn't sleep,\" says Bess. \"That's all it was. Everyone tells it like she was a witch. She couldn't sleep, and she went down to the well-house for the cool, and it was nice to her.\" She salts something. \"I sleep like the dead, me. I make sure of it.\"",
  "She gives you the heel of the loaf, hot, and stands over you. It turns out you have not eaten since yesterday. She knew. She always knows. It must be a terrible way to live."],
 bark=["Forty mouths and one ladle. I've had worse odds.","He looked at my soup. Dov. He looked at it for a good long while. I think it was the soup.","You can't be frightened and hungry. There isn't room. So.","I lay one extra. I don't know who for. It's always gone."],
 held=["I'd a lovely sit-down. With a lady. Isn't that daft? I never sit down.","What if I just didn't light it, tomorrow? Would it be so bad? It'd be quiet.","I laid the table and I put nothing on it. It looked so clean."],
 scenes=[
  s(4,"Bess would like it known","\"I don't care either way,\" says Bess, slamming a lid. \"I'd just like it known. He comes in at six every morning off the wall, and he takes his hat off, and he says *Morning, Bess*, and he eats it, and he goes. Forty days. FORTY. A person could be dead.\" She is scarlet. She is beating an egg that has never done anything to anyone.",
    o("\"Shall I say something to Dov?\"","\"Don't you DARE,\" says Bess. And then, when you have got as far as the door: \"What would you say?\"",warm=10,toll=-6,flag='sweet'),
    o("\"Say 'Morning, Dov' back.\"","There is a terrible silence. \"I never have,\" says Bess Orrin. \"Forty days. Oh, my God. I never have.\"",warm=14,toll=-8,flag='sweet')),
  s(5,"The kitchen table","She has asked Dov herself, in the end, across the kitchen table, with a spoon in her hand, at full volume. He took his hat off, but he already had it off, so he did it with nothing. They want you to do the words. There is nobody else. You say you don't know any words. \"You come home every time,\" says Bess. \"Say those.\"",
    o("Marry them","You say them. You say, you come home every time. It turns out to be nearly the whole of it.",wed=1,mood=12,toll=-25,warm=14),
    o("\"Wait until it is safe\"","\"Ha!\" says Bess, not unkindly. She pats your face with a floury hand and goes and gets Jonah's barrel, and stands on it, and does it herself.",wed=1,mood=8,toll=-10),need='dov')],
 fate="Nobody lit the range. That was how you knew. Bess was sitting at the long table with her hands in her lap, and forty places laid, and forty clean plates, and she would not get up. By evening she had stopped answering. By morning she had stopped.",
 bury=[o("Eat together. All of you. Now.","Everyone brings what they've got. It is dreadful. There isn't a scrap left.",mood=8,toll=-8),o("\"She laid one extra.\"","You look along the row of them, and you can see each one working out that it was theirs.",mood=5),o("Read out her list of who doesn't like turnip","It is a long list. She had you down. You'd never said.",mood=4,toll=-4)],
 after={'1':"Six in the morning. Everybody was awake, and nobody could think why.",'3':"The soup was too quiet.",'7':"You found a jar with your name on it. Pears. SAVE FOR A BAD ONE. You put it back. Not yet.",'14':"Somebody put the ladle away wet. Nobody shouted. It was awful."},
 letter=("Bess's Turnip List","""HARL no turnip
JONAH says he likes it, gives it to the dog
THE CRANE GIRL eats round it in a square
DR V no turnip, no onion, no talking
THORNE eats everything like it was orders
MAUD none for her, she gives hers away so give her double
THE BIG ONE (you) hates it, has never said, goes a bit still

DOV would eat a boot. Doesn't look at the plate. Looks at me

NOTE TO SELF you're allowed to sit down for five minutes. FIVE.
NOTE there is a lady says ten""")),

dov=dict(name='Dov Harker',skill='soldier',flaw='forgetful',look=2,tint=.6,day=5,at='watchtower',thing='counter',who='Night watch. Says about nine words a day.',
 hi=["You're in. Right.","Saw you from the ridge. Put the kettle on.","Mm."],
 come=("A man who has already been working","You find out about Dov Harker on his third day here. He came in at night, saw that there was nobody on the west side, and went and stood on the west side. No one had liked to ask. He has eaten nothing. When you tell him he can come down now he thinks it over. \"Who's got it, then?\" says Dov."),
 sit=["You stand a watch with him. Four hours. Around the third he says, \"Owl,\" and it is an owl.",
  "\"I forget things,\" says Dov. \"Got hit. Had a brother, I think.\" He looks at the trees. \"I'd know him if he shouted.\"",
  "He has whittled you something. It might be a dog. It might be you. He is watching, sideways, to see if you'll be able to tell, so you tell him it is just like."],
 bark=["Quiet.","Bess did eggs.","West side's mine.","Counted them in. Counted twice. You're supposed to only do it once."],
 held=["Forty-one on the low field. Every night. Then a bit of a gap. Then a chap.","He asked how many we were. I nearly said.","I said."],
 scenes=[
  s(4,"Nine words","He has come to see you on purpose. He takes off his hat. \"How'd you tell somebody,\" says Dov, and stops, and turns the hat all the way round by the brim. \"If the food. If you didn't only go in for the food.\"",
    o("\"Like that. Say it just like that.\"","He nods slowly. He goes out saying it under his breath, all the way across the square, so as not to forget.",warm=14,toll=-8,flag='sweet'),
    o("\"Take her something.\"","He takes her an owl. It is a whittled one, thank God. It lives on the shelf over the range and nobody else is allowed to dust it.",warm=12,toll=-6,flag='sweet')),
  s(6,"What the watch saw","\"There's one goes past,\" says Dov. It costs him something to say so much. \"The thin fellow. He does the houses of a night, pointing. Does every window. Every bed. Does the graves. And there's one stone, he goes past. Like it was a gap in a fence.\" You ask him which. He rubs the scar over his ear. He is ashamed. \"Had it this morning,\" says Dov. \"It's a short name. Letter's wrong on it.\"",
    o("\"You did well.\"","He goes back up. A bit later you see him stop on the ladder, and stand there trying to remember what it was that he was pleased about.",warm=10,flag='past'),
    o("Have him draw the letter","He draws a T. The bar is crooked. He looks at it, and shrugs, and gives you the stick back.",warm=8,flag='past'))],
 fate="They found his hat on the west side. He had told the thin man how many you were, and it had been bothering him; and he had gone down to take it back.",
 bury=[o("\"Who's got the west side, then?\"","Eleven hands go up. Eleven. You had not known there were eleven of them who could climb it.",mood=6,safe=4),o("Nine words","You say nine words. You counted them out beforehand. They were enough, and he would have thought it was a bit much.",mood=4,toll=-6),o("Put the owl in","Then you go and get it out again, because of Bess's face, and put it back on the shelf over the range, where nobody else is allowed to dust it.",mood=4)],
 after={'1':"Two eggs, at six o'clock, on the end of the table. They stayed there.",'3':"There was an owl. Nobody said so.",'7':"Bess said \"Morning, Dov\" to the door. She was not confused. She had just decided she was going to go on saying it.",'14':"You looked west before you knew that you were doing it."},
 letter=("Things to Remember (in a tin)","""west side
hat
her name is BESS
she does not like it if you just stand there, say morning
the one who comes home: LEAVE THE LAMP
don't tell him how many
don't tell him how many
don't tell him how many

I had a brother. His name was NED. He could whistle""")),

tam=dict(name='Tam Pell',skill='scout',flaw='bitter',look=0,tint=.08,day=9999,at='gate',thing='',who='The only one who ever got out. Until somebody told his mother.',
 hi=["Still here. Both of us.","You look like I did.","I dream about a kitchen. It's got a window over the sink."],
 come=("Who told her?","He comes out of the trees at dusk, walking, very clean, with a surveyor's chain over his shoulder. He is not nineteen. He is nearly thirty, there is gray in his beard, and there is a ring on his hand. He stops with his toes on the line where the gate shuts. He looks up at the lamp on the left, low and square. You have never seen a face do that. \"No,\" says Tam Pell. \"No, no. Who told her?\" And then the small door bangs open, and it does not matter what he says, because she has got him."),
 sit=["\"Ten years,\" says Tam. \"I'd a shop. I'd got a shop with a bell on the door, and I never minded the bell.\" He looks at you until you look away.",
  "He shows you the ring. You ask her name, and he tells you, and asks you to say it too, now and then, in case.",
  "\"She buried me and I could go. That's all it ever was. You want to know the way out? It's my mother on her knees in the mud.\" He throws a stone at the well. \"Try asking someone for that.\""],
 bark=["There's a town called Marrow Ford. It's got a market. I'm just saying it so that somebody's said it.","She cuts my meat up. I'm twenty-nine.","The road's straight, you know. It's dead straight. It's us that bend.","I'd do the same as you. That's what I can't forgive."],
 held=["","",""],
 scenes=[s(4,"One in, one out","He finds you by the stone with his name on it. \"It works like a till,\" says Tam. \"You go in the book when you're born, or you walk in, it doesn't mind which. You're out of it when somebody's truly done with you. Weeps, and means it, and shuts the lid. If you're dead when they do it, you're dead. But I was only late.\" He puts his boot on the grave. \"In and out. It comes to nothing. So it let go of me. It didn't even notice. And then you went and made her happy.\"",
    o("\"I'm sorry.\"","\"Are you?\" says Tam. He considers it. \"She sang this morning,\" he says. \"Doing the wick. I'd forgotten she did that.\" He walks away. He does not go far. There isn't any far.",toll=8,warm=10,flag='rule'),
    o("\"I would do it again.\"","\"Yes,\" says Tam. \"That's what keeps the gate shut.\"",warm=6,flag='rule'))],
 fate="",
 bury=[o("Do not say he is at peace","You say he had a shop, and that it had a bell on the door. You say her name for him.",toll=-6,mood=3),o("Weep, and mean it","You do. You wait. Nothing lets go of anything. He really was dead this time.",toll=6),o("Leave the box empty","Just in case, you tell them. They look at you, and then at the trees, and one by one they nod.",mood=3)],
 after={'1':"You said her name, now, in case.",'3':"Maud has set two cups out. She has not lit the lamp.",'7':"You asked a trader about Marrow Ford. They had never heard of it. They'd have to have come from somewhere, though. You said that to yourself several times.",'14':"The road's straight. It's us that bend."},
 letter=("To Whom It May Concern, Marrow Ford","""If this gets to you then the road is not what I think it is, and I'd be glad.

Annie. I did not leave. I went out to bring in the sign, because of the wind. It was dusk. I heard my mother laugh.

That's all. I've gone over it. I heard my mother laugh, the way she did before, and I turned round, and there were trees.

She was so happy. Somebody had told her I was alive. I want to hate them, and I've tried, and every time I get a good hold on it she comes in and cuts up my dinner.

Shut the shop at five. You always stay open too late.

Grieve me, love. Do it properly. Do it with your whole heart, and don't you ever, ever stop halfway. It's the only thing that opens it.""")),
)
THINGS=dict(
caller=dict(name='The Caller',icon='sleep',col='8fb4e8',what='It stands outside doors and uses the voices of the dead. It is always cold. It only ever wants to be let in.',
 seen="Something has been calling to {a} at night, in a voice that {a} knows.",
 ask="You sit in the dark with {a} and you do not cover your ears. It is very good. It gets the laugh right. And because it has only ever had the voices of people it has kept, there is one name you wait for all night, that {a} says over and over, and that it never once answers to. When you ask it for that voice there is a silence, and then, quite humbly, it says: *I haven't got him.*",
 letters="aenlps",sit="You talk over it. You talk all night, about nothing, about fish, until your voice cracks, and when it gets light {a} is asleep with a hand wound in your coat."),
grey=dict(name='The Gray Lady',icon='physician',col='b8b4c0',what='She comes to the tired at four in the morning. She has never told a lie. She only wants everyone to be able to stop.',
 seen="{a} has been getting very calm, and talks about a woman in gray.",
 ask="She sits down on the other side of the bed. She has nice hands. You ask her if anyone has ever got out, and {a} stops breathing, and she tells you, because she does not lie: *One. His mother let him go. I have never seen anything so cruel. Everyone else's mother holds on.* Then she asks you how long it is since you slept.",
 letters="hktmuo",sit="You open the shutters. You bang pans. You make {a} walk up and down, and up and down, and sing the rude one about the miller. At four o'clock somebody sighs behind you, very patiently. You sing louder."),
counter=dict(name='The Thin Man',icon='census',col='d8c890',what='He stands where the lamplight stops, pointing. He is not cruel about it. He has a great deal to get through and he would like the number to come out.',
 seen="{a} has started counting, very quietly, all day long, and does not seem to know it.",
 ask="You stand at the edge of the lamp with {a}, and he does you both. You feel it in your teeth. He is courteous about it. You ask him what the number is. He goes back through his pages, and wets his thumb. *It ought to be even,* he says. *In and out. It has been one short for ten years.* And he looks at you, for some time, with the pencil lifted. *You,* he says, *don't come out at one either.*",
 letters="dyfrwi",sit="You throw his count. It is the only thing you can think of. You shout numbers, any numbers, seven, ninety, four, all night long, until {a} is laughing and crying and shouting them too, and out past the lamp someone patiently turns back to the first page."),
)
BANTER=dict( # what the ordinary people of the town say about the ones who are gone
 lost=["I keep saving things up to tell {d}.","{d} would've known what to do.","Somebody's sat in {d}'s place. They didn't know. I could have killed them.","Don't move that. That's {d}'s.","You did what you could for {d}. I'm supposed to say that. I do think it."],
 chosen=["You went to the other door. I know why. I'm not saying anything.","I'd have liked to be asked. Which one. I'd like to have been asked."])
