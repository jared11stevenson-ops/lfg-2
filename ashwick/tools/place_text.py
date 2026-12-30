"""The named places of each forest (world/places.gd builds them). Read LORE_BIBLE.md, "Named places", before adding one.
id: (forest, name, prompt, what happens when you touch it, {spoils}, page title, page)"""
P=dict(
pews=('pines','The Choir Stalls','Hold to press a key','Somebody turned the page for you',dict(cloth=6,gold=20),'Seating Plan',"""REHEARSALS WILL BE HELD OUT OF DOORS until further notice, as the roof has been giving us an echo. A. LISLE.

*Altos, front.* Mrs Pike. Mrs Tull. Dora (when her chest allows).
*Sopranos.* The two Miss Goodes, NOT together.
*Tenors.* Mr Pell. Mr Pell will kindly stop bringing the dog.
*Basses.* Whoever comes.

*Front row, left hand end:* leave this free. He has been every week and he is always early. I have not liked to ask his name.

He does not sing. He only moves his mouth, and he is very good. He has every word.

It took me until last Thursday to work out what was bothering me. I had thought he was following us."""),
cut=('pines',"Sayle's Cut",'Hold to feel for the notch','It is on this one too',dict(stone=24,iron=8),'Survey Notes, On the Hill',"""E. SAYLE, SURVEYOR. The hill north of the road, which is on nobody's map, including the two I have drawn.

*Tuesday.* Took levels. Good gray stone in big blocks, well bedded. Somebody has cut the road through it very clean and left no spoil. Ate my lunch against a block with a notch in the shoulder, about the size of a loaf. The boy put his sandwich in it.

*Wednesday.* Boy found another with a notch. We were pleased. We thought, quarrymen.

*Thursday.* I have been a fool about this and will set it down in order.

The notch is on every stone. It is on top, or underneath, or round the back, where you have to dig to get your hand in. Some of them are ten feet high and some would go in a pocket. I took a rubbing of the first and carried it about the hill all day like a woman trying to match a button.

There are not a great many stones here. There is one. It has been turned over, and stood on its end, and pulled, and used again. Whoever built this had seen a stone. They had seen just the one, and they were making it do.

The boy laughed, and then he stopped laughing and asked why a person would need to build a hill. I said I didn't know. I said maybe they had only ever been told about them.

*Friday.* Did not go up.

I had my breakfast at the tavern window and watched people go by to work. I had never before noticed how many of them favor the left leg."""),
supper=('pines','The Long Supper','Hold to sit down','Every candle leans toward you',dict(food=30),'Hire of Chairs',"""To the Harvest Supper Committee, from Jos. Marrable, FURNITURE LET BY THE DAY.

Hire of trestles ............ 4
Hire of chairs ............ 24
One cloth, white, long
Delivered Saturday, in good order, and counted by your Mr Pell and by me.

Collected Monday: trestles 4, cloth 1 (gravy). Chairs 25.

Madam, I do not charge for returning more than you were sent, but I would like to know whose it is. It is not one of mine. It is a better chair. My wife wants to keep it.

I am writing again because you have not answered, and because it was in the kitchen this morning and we had left it in the cart. It is pulled up to the table. It is at my place.

I put my hand on the seat, the way you do."""),
fold=('pines','Eli\'s Fold','Hold to count them','They all turn round',dict(cloth=10,food=8),'Pebbles in a Coat Pocket',"""One coat, sheepskin, both pockets full of pebbles. A shepherd moves one across for each head that goes by. There is a letter in with them, that he had been meaning to send down.

*Josiah. All well here. The ewe with the bad foot is mending. I had a cheese off the Pikes, tell them thank you.*

*I have ninety-nine. I know what you will say. I have done it by the gate and by the wall and by the ears. I did it left handed. You used to say I could lose my own feet in the bath.*

*So on Tuesday I got up on the wall at noon, when it was bright, and did it by the shadows, since a shadow keeps still and does not push in.*

*Josiah, there were a hundred.*

*I would come down and tell you, but I do not like to turn my back on it until I have worked out whose it is.*"""),
ribbons=('pines','The Wishing Tree','Hold to tie one on','There is already one with your name',dict(herbs=8,gold=25),'The Ribbons You Can Still Read',"""*That Dora notices.*

*a dog. or a different brother*

*For Mother's hands to ease by the spring.*

*That Mr Lisle be taken by a cold. Only a cold.*

*Five pounds.*

*That Dora goes on not noticing, I have thought about it.*

*For it to be a girl.*

*FIVE POUNDS*

And low down, about where you could reach if you were six and had been given a bit of blue wool because all the ribbon was gone:

*i wish everybody would come home*

Somebody has tied another piece of the same wool next to it. It is a good deal newer. The writing has not got any older, but it presses harder.

*thats enough now*"""),
beds=('pines','The Turned-Down Beds','Hold to feel the sheets','One of them has been slept in',dict(cloth=8,herbs=4),'Notes for the New Girl',"""There are nine beds. You will change all nine every morning, whether they have been slept in or not. They will not have been slept in.

Hot brick in each at eight. Corners like an envelope. Mrs Marrable looks at the corners.

I know it is outdoors. It was an inn when I started.

If it rains, do them wet.

You are not to lie down on one, however tired you get. Betsy lay down on one. She is very happy, and you can see for yourself how she keeps her corners.

Guests come after midnight and they do not ring. You need not get up. Only listen, and in the morning put down how many. If they ask you where the road goes, say, *Breakfast is at seven.* They seem to like that.

It is a good place. You get Sundays.

The ninth bed is yours."""),
cross=('pines','Fingerpost Cross','Hold to read the arms','It was not pointing that way before',dict(wood=12,gold=15),'A Complaint About a Signpost',"""To the Clerk of Works.

Sir, you ask me to explain the fingerpost. I was paid to paint three arms with the name of the place each road goes to, and I did.

ASHWICK, 1 mile.
ASHWICK, 4 miles.
ASHWICK.

I walked them first. I am a careful man. If the Meeting would like it to say something else, then the Meeting can go and find out where something else is.

I did go back and do as you asked. I put ELSEWHERE on the long arm, in the good yellow. I was sorry to do it. It is a lovely word to letter. In the morning it was dry, and it said what it said before, in my hand, with my drips.

You ask as well about the fourth arm. I have told your boy twice there is no fourth arm. I painted three.

He says it points at whoever is reading. I said then don't read it."""),
ferry=('marsh','The Landing','Hold to untie the boat','It knows the way',dict(wood=8,gold=30),'Table of Fares',"""Painted on a board, in white, by somebody who took the trouble to rule lines first.

GROWN PERSONS ... 2d.
CHILDREN ... 1d.
SHEEP, the score ... 10d.
A COFFIN ... by arrangement. *Bearers go free.*
FIDDLERS ... no charge, if they will.

RETURN

There was a price after that. It has been painted out. It has been painted out a great many times, in a great many whites, until it stands up off the board like a scar.

Underneath, in chalk: *Back in an hour.*

The chalk is fresh. It is always fresh. There is a little tin nailed under the board to catch the dust when he wipes it off and writes it again, and the tin is full, and there is a heap beneath the tin, and the heap has got grass on it."""),
yard=('marsh','Hester Cobb\'s Yard','Hold to feel if they are dry','The line goes tight',dict(cloth=14),'Peg Bag',"""It is a child's frock sewn shut at the hem. There are forty-one pegs in it and a bit of paper.

*Collars down or they mark. In before the dew. Mend as you go, for if you leave it till Friday it is a mountain.*

*They come in wet of an evening and I do not ask. I say, off with that, and I turn my back while they do it, the big ones are shy. Then I hang them out again. It is no trouble. It gives you something to look at.*

*There was one over, Sunday. I went down the line twice. It is a shirt, and it was right at the end by itself, and it is a man's.*

*It has been let down at the sleeve four times and turned at the collar. They are my stitches. I never made it.*

*I held it up to me. He must be ever so tall.*"""),
school=('marsh','The Drowned Schoolroom','Hold to pick up the chalk','Somebody is waiting for the answer',dict(salt=8,cloth=6),'Lines',"""A slate, from the desk at the back. It has been wiped with a sleeve and written on again, and you can see a little of every time before.

*I must not count out loud*
*I must not count out loud*
*I must not count out loud*
*I must not count out loud*
*I must not count out loud*
*We must not count out loud*
*We must not count out loud because he joins in*"""),
steeple=('marsh','The Sunk Church','Hold to listen at the slates','They are on the second verse',dict(iron=8,gold=30),'From the Verger, on the Subsidence',"""To His Grace. Sir, you ask whether we can still be called a church.

We go down nine inches in a year. It is very gentle. One gets into the way of it. We gave up the front door in my father's time, and after that we used the windows, and for a while I am told it was thought quite dashing.

At Easter we met in the belfry. There were eleven of us and we had to stand. It was a good service. There is a fine view.

I would not trouble you over damp, sir. It is about the responses.

When Mr Fenn says, *Lift up your hearts*, we say our part. And then we wait, because it would be rude not to. And it comes up through the floor. It is a beat behind us. It is very well attended.

He has asked us to try leaving the gap out.

They did not leave it out."""),
nursery=('marsh','The Reed Nursery','Hold to rock one','Something settles',dict(herbs=8,cloth=6),'Night Nurse\'s Book',"""10. All quiet.

11. All quiet. Fed the stove.

12. All quiet.

1. Number four restless. Rocked her.

2. I had better put down here that there is nobody in number four. There is nobody in any of them. I was told that when I came, very kindly, by a lady with a hat. There have been none for years and they do not like to close the ward. I said it was all the same to me. I had a cot at home I was used to looking at.

2.30. Rocked her.

3. All quiet.

4. Put my hand in to straighten the blanket, and something took hold of my finger.

It was very cold. It was not strong. They never are, to begin with.

5. All quiet. I have not moved. I do not want to wake her."""),
mill=('marsh','Marrow Mill','Hold to stop the wheel','It would rather not',dict(food=24,seeds=4),'Miller\'s Reckoning',"""The stream went in August. I took the bar off to grease her, and she turned.

I thought, well, wind.

*Sept.* She goes from dusk till about four. I have not put anything in the hopper. There is a sack full at the bottom every morning and it is lovely stuff. It is whiter than I ever got it.

*Oct.* Sold nineteen sacks. The vicar's housekeeper says her loaves have never stood up so well.

*Nov.* Weighed it, for something to do. It is the same every night, to the ounce. I will not put down what it weighs. I put it down once, and my wife looked at the paper and went and stood in the yard. She said, *that is what our Joe weighed.*

*Dec.* People will want bread. It is a hard winter. You cannot tell people in December that they are not to have bread.

*Dec.* Put it through the fine sieve.

*Dec.* A button."""),
shoes=('marsh','The Last Dry Place','Hold to kneel down','They were facing the water',dict(gold=20,herbs=6),'Cobbler\'s Tickets',"""They are set out in pairs along the edge, toes to the water, the way you leave them outside a room with a good carpet. There is a paper ticket tied to every one.

*Knew them straight off. I soled the lot in the spring, on account, and I never sent the bill after. You would not.*

*I thought I would take them in and give them a polish. It is what I know how to do. So I turned one over.*

*I put a quarter inch of oxhide on that. It is worn through. It is worn through and it has been stuffed with paper and it has worn through the paper. There is not that much road. I have lived here all my life and there is not that much road.*

*And somebody has been round every pair with a knife, and slit the toes. It is neatly done.*

*It is what you do. It is what we all do, when they are growing, and there is no money till Friday.*"""),
foundry=('ashen','Goode\'s Foundry','Hold to put your hand on the bell','It has been ringing the whole time',dict(iron=18),'Goode\'s Second Daybook',"""I have not told the vicar I am casting again. It is my own metal and my own time.

It wants a sister, that is all I thought. You would not leave one cow in a field.

No. 1. Poured clean. Cracked as it cooled.
No. 2. The same. My fault, I hurried it.
No. 3. The same.
No. 7. The same. I did not hurry.

It was my wife who saw it. She had come out with my tea. She said, *Bart, it's the same crack.* I said they are all alike, cracks, and she went and got her pattern paper and laid it on No. 7 and rubbed it with a coal, and then laid it on No. 3.

So we had it on the kitchen table. It comes down from the lip, it goes along a bit, there is a kink, and it stops at a round place where the metal is thin.

She put her finger on the top of it. She said, *That's our front door.* She went along. *That's where you turn by the Pikes'.*

I said, and what is that at the bottom then? And she looked at me, because she had only just that minute come in from there, with the water for the tea."""),
row=('ashen','Lamplighters\' Row','Hold to warm your hands','The fires come up, one house at a time',dict(iron=8,wood=10),'Rent Book',"""LAMPLIGHTERS' ROW. Nos. 1 to 19. Property of the Meeting.

The Row burned down on the ninth of March, every stick. I went out and looked at it. I wrote *Nil* against each number, and ruled it off.

LADY DAY. Rents received: 19.
MIDSUMMER. Rents received: 19.

It is in an envelope, on my desk, when I unlock. It is the right money. I have to put it down on the blotter for a bit before I can pick it up.

MICHAELMAS. Rents received: 19. No. 11 asks can anything be done about the draught.

CHRISTMAS. Rents received: 19. No. 4 has sent a card. It is a drawing of the Row. They are all outside, in their hats, and they have drawn the fire in too, going up behind. They have made it look so cosy.

LADY DAY. Rents received: 20.

I went and got the plan out. There is no No. 20. If there were, going by the numbers, it would be this office."""),
burners=('ashen','The Burners\' Camp','Hold to ask them the time','They had been waiting for somebody to ask',dict(wood=20,salt=4),'How to Mind a Mound',"""Told to my nephew, who is to have the trade.

You build her up and turf her over and light her in the middle. Then you sit. It is five days for a good one. If she gets a breath of air she is off, and that is your winter gone. So one of you is always watching.

You will want a stool with the one leg. Then if you drop off you go over, and that wakes you. My father's trick. It has never let me down.

There are four of us on this one. We have not said a great deal. You don't.

She has been a while, this one. I have rather lost hold of the days. What I notice is that nobody has gone over. Not Harry, and Harry is a terror for it.

I have been meaning to say something to Harry. I have been looking at him across the smoke, and thinking how well he is sitting.

She smells very nearly done. It is a good smell. It is like Sundays."""),
king=('ashen','The King\'s Bed','Hold to touch the bone','Somewhere, something gets up',dict(bone=18),'Butcher\'s Bill',"""To the Meeting, for dressing one stag, the big one, day of the Hunt.

It took eleven to hang him. I gave him out by the pound, as I was told to, a parcel for every door, and I kept nothing back but the bones, and those I put in the yard.

My wife says I am to put the rest or not sleep.

There were nineteen ribs, at the finish. I boiled them myself. When I came down to feed the pigs there were twenty. I thought, you have miscounted, you had a drink in you.

That was six winters ago. They have been a deer's ribs and a horse's ribs. I have moved the fence twice. He does not trouble the pigs. In the frost there is a sort of warm place over him, where it does not settle, and the cat goes in there.

I would like the Meeting to come and see it, and I would like the Meeting to bring back anything they have got left. I do not care what state it is in.

He is only a leg short, and I know who had the leg. It was us."""),
ring=('ashen','The Shooting Party','Hold to stand on the mark','You hear them all take a breath',dict(gold=35,bone=6),'Arrangements for the Day',"""GENTLEMEN will please be in their seats by half past three.

There are eight high seats, and you will see that they have been put up in a ring, facing in. This is not a mistake. Please do not turn them round. Mr Marrable turned his round.

There will be nothing until four. Sandwiches are in the tin.

At four somebody will come out of the trees and walk to the middle. He will look as if he has lost his way, and he will look like someone you are fond of. Everybody sees a different one. It is thought best not to compare.

He will look up at each of you in turn. He takes his time about it.

You are only asked to do what you did before.

If you find that you cannot, that is quite all right, there is no shame in it. Just stay in your seat and keep still.

And then next year, you see, it will be your turn to walk."""),
hands=('ashen','The Show of Hands','Hold to put yours up','All but one of them go down',dict(stone=14,iron=6),'Teller\'s Sheet',"""*That nobody should ever have to leave.*

FOR: strokes, in fives, tied up like little gates. There are a great many of them. The teller has a neat hand and was enjoying himself.

AGAINST: 1.

The 1 has been crossed out. Beside it, small:

*Went to the back to make sure. It was one of the children, she ought to have been in bed. I said, are you for or against, my love? She said she was not either one, she had only put her hand up because she had a question.*

*I said, what is it?*

*And Josiah was looking at the clock, and there was the cake to cut. I said, ask your mother.*

*I have put her down as For.*"""))
