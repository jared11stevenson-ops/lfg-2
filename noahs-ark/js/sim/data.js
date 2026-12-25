// Static game data. Scripture is quoted from the King James Version.
export const TOTAL_YEARS = 200;            // Noah aged 400 to 600 (Gen 7:6)
export const START_AGE = 400;
export const START_AM = 1456;              // Anno Mundi by the Masoretic genealogies; flood in 1656

export const RES = {
  wood:  { name: 'Gopher wood', where: 'the gopher forest, north-east' },
  pitch: { name: 'Pitch',       where: 'the slime pits, south-east' },
  grain: { name: 'Food',        where: 'the field beside your tents' },
  cord:  { name: 'Cord',        where: 'the flax by the lake, west' },
};

// tier = how hard it is to win (see THROWS) and what traders ask for it. life/breed in years. feed = food per year.
// temper: calm grazers barely run, shy ones bolt, fierce ones charge.
const K = (id, name, biome, tier, temper, life, breed, feed, speed, ref, verse, extra = {}) =>
  ({ id, name, biome, tier, temper, life, breed, feed, speed, ref, verse, clean: false, ...extra });
export const SPECIES = [
  K('sheep','Sheep','meadow',1,'calm',22,3,.06,4.2,'Genesis 4:4','And Abel, he also brought of the firstlings of his flock and of the fat thereof.',{clean:true,m:'Ram',f:'Ewe'}),
  K('goat','Goat','meadow',1,'calm',22,3,.06,4.8,'Proverbs 27:27','And thou shalt have goats’ milk enough for thy food.',{clean:true,m:'Billy',f:'Nanny'}),
  K('ox','Ox','meadow',2,'calm',30,4,.14,4.6,'Isaiah 1:3','The ox knoweth his owner, and the ass his master’s crib.',{clean:true,m:'Bull',f:'Cow'}),
  K('horse','Horse','meadow',2,'shy',36,5,.13,9.2,'Job 39:19','Hast thou given the horse strength? hast thou clothed his neck with thunder?',{m:'Stallion',f:'Mare'}),
  K('hare','Hare','meadow',1,'shy',14,1.5,.02,8.2,'Leviticus 11:6','And the hare, because he cheweth the cud, but divideth not the hoof.',{m:'Buck',f:'Doe'}),
  K('dove','Dove','meadow',1,'shy',16,2,.01,7,'Genesis 8:11','And the dove came in to him in the evening; and, lo, in her mouth was an olive leaf pluckt off.',{clean:true,bird:true,m:'Cock',f:'Hen'}),
  K('hart','Hart','forest',2,'shy',26,4,.09,9,'Psalm 42:1','As the hart panteth after the water brooks, so panteth my soul after thee, O God.',{clean:true,m:'Hart',f:'Hind'}),
  K('fox','Fox','forest',1,'shy',18,3,.04,8,'Song of Solomon 2:15','Take us the foxes, the little foxes, that spoil the vines.',{m:'Dog fox',f:'Vixen'}),
  K('wolf','Wolf','forest',2,'fierce',22,3.5,.07,8.4,'Isaiah 11:6','The wolf also shall dwell with the lamb.',{m:'He-wolf',f:'She-wolf'}),
  K('boar','Boar','forest',2,'fierce',22,3,.08,7.4,'Psalm 80:13','The boar out of the wood doth waste it.',{m:'Boar',f:'Sow'}),
  K('bear','Bear','forest',3,'fierce',34,6,.13,7.6,'1 Samuel 17:37','The LORD that delivered me out of the paw of the lion, and out of the paw of the bear.',{m:'He-bear',f:'She-bear'}),
  K('raven','Raven','forest',1,'shy',24,3,.01,7,'Genesis 8:7','And he sent forth a raven, which went forth to and fro.',{bird:true,m:'Cock',f:'Hen'}),
  K('zebra','Zebra','savannah',2,'shy',32,5,.12,9,'Job 39:5','Who hath sent out the wild ass free?',{m:'Stallion',f:'Mare'}),
  K('giraffe','Giraffe','savannah',2,'calm',36,7,.16,7.4,'Genesis 1:25','And God made the beast of the earth after his kind.',{m:'Bull',f:'Cow'}),
  K('ostrich','Ostrich','savannah',2,'shy',34,4,.07,10,'Job 39:13','Or wings and feathers unto the ostrich?',{m:'Cock',f:'Hen'}),
  K('lion','Lion','savannah',4,'fierce',28,5,.13,9,'Proverbs 30:30','A lion which is strongest among beasts, and turneth not away for any.',{m:'Lion',f:'Lioness'}),
  K('elephant','Elephant','savannah',4,'fierce',70,10,.3,6.6,'1 Kings 10:22','Bringing gold, and silver, ivory, and apes, and peacocks.',{m:'Bull',f:'Cow'}),
  K('rhino','Rhinoceros','savannah',4,'fierce',50,9,.24,7.8,'Numbers 23:22','He hath as it were the strength of an unicorn.',{m:'Bull',f:'Cow'}),
  K('camel','Camel','desert',2,'calm',40,6,.13,6.6,'Genesis 24:64','And Rebekah lifted up her eyes, and when she saw Isaac, she lighted off the camel.',{m:'Bull',f:'Cow'}),
  K('serpent','Serpent','desert',2,'fierce',24,3,.02,4.4,'Genesis 3:1','Now the serpent was more subtil than any beast of the field which the LORD God had made.',{m:'Male',f:'Female'}),
  K('tortoise','Tortoise','desert',1,'calm',120,12,.02,.7,'Leviticus 11:29','The weasel, and the mouse, and the tortoise after his kind.',{m:'Male',f:'Female'}),
  K('wildgoat','Wild goat','mountain',2,'shy',24,4,.06,8.6,'Psalm 104:18','The high hills are a refuge for the wild goats; and the rocks for the conies.',{clean:true,m:'Buck',f:'Doe'}),
  K('leopard','Leopard','mountain',3,'fierce',26,5,.1,9.4,'Isaiah 11:6','And the leopard shall lie down with the kid.',{m:'Leopard',f:'Leopardess'}),
  K('eagle','Eagle','mountain',2,'shy',36,6,.03,8,'Isaiah 40:31','They shall mount up with wings as eagles.',{bird:true,m:'Male',f:'Female'}),
  K('crane','Crane','wetland',1,'shy',34,4,.03,7,'Jeremiah 8:7','The turtle and the crane and the swallow observe the time of their coming.',{bird:true,m:'Cock',f:'Hen'}),
  K('hippo','Hippopotamus','wetland',4,'fierce',50,8,.24,6.8,'Job 40:15','Behold now behemoth, which I made with thee; he eateth grass as an ox.',{m:'Bull',f:'Cow'}),
  K('crocodile','Crocodile','wetland',3,'fierce',60,7,.1,5.6,'Job 41:1','Canst thou draw out leviathan with an hook?',{m:'Bull',f:'Cow'}),
  K('peacock','Peafowl','jungle',1,'shy',24,3,.03,6,'Job 39:13','Gavest thou the goodly wings unto the peacocks?',{m:'Peacock',f:'Peahen'}),
  K('ape','Ape','jungle',3,'calm',44,7,.12,6.8,'2 Chronicles 9:21','Ivory, and apes, and peacocks.',{m:'Male',f:'Female'}),
  K('tiger','Tiger','jungle',4,'fierce',28,5,.13,9.2,'Psalm 50:10','For every beast of the forest is mine, and the cattle upon a thousand hills.',{m:'Tiger',f:'Tigress'}),
];
export const THROWS = [0, 1, 1, 2, 3];      // good net throws needed, by tier
export const SP = Object.fromEntries(SPECIES.map(s => [s.id, s]));
export const BIOMES = { meadow:'the meadows', forest:'the gopher forest', savannah:'the eastern plains', desert:'the south-east desert', mountain:'the northern mountains', wetland:'the western lake', jungle:'the south-west jungle' };

// Dimensions and order follow Genesis 6:14-21.
export const STAGES = [
  { id:'frame', name:'Raise the frame', wood:50, labour:26, ref:'Genesis 6:14', verse:'Make thee an ark of gopher wood.' },
  { id:'lower', name:'Lower storey', wood:85, labour:38, ref:'Genesis 6:15', verse:'The length of the ark shall be three hundred cubits, the breadth of it fifty cubits, and the height of it thirty cubits.' },
  { id:'second', name:'Second storey', wood:95, labour:42, ref:'Genesis 6:16', verse:'With lower, second, and third stories shalt thou make it.' },
  { id:'third', name:'Third storey', wood:105, labour:46, ref:'Genesis 6:16', verse:'With lower, second, and third stories shalt thou make it.' },
  { id:'rooms', name:'The rooms', wood:90, labour:42, ref:'Genesis 6:14', verse:'Rooms shalt thou make in the ark.' },
  { id:'roof', name:'Roof and window', wood:90, labour:42, ref:'Genesis 6:16', verse:'A window shalt thou make to the ark, and in a cubit shalt thou finish it above.' },
  { id:'door', name:'The door', wood:30, labour:14, ref:'Genesis 6:16', verse:'And the door of the ark shalt thou set in the side thereof.' },
  { id:'within', name:'Pitch it within', pitch:55, labour:22, ref:'Genesis 6:14', verse:'And shalt pitch it within and without with pitch.' },
  { id:'without', name:'Pitch it without', pitch:85, labour:32, ref:'Genesis 6:14', verse:'And shalt pitch it within and without with pitch.' },
  { id:'food', name:'Lay up food', grain:150, labour:18, ref:'Genesis 6:21', verse:'And take thou unto thee of all food that is eaten, and thou shalt gather it to thee.' },
];

export const TOOLS = {
  axe:    { name:'Axe',     levels:['Stone','Copper','Bronze','Iron'], what:'More wood and faster building', cost:[{grain:30,cord:6},{grain:55,pitch:20},{grain:90,pitch:40}] },
  net:    { name:'Net',     levels:['Flax','Knotted','Weighted','Master'], what:'Longer throw, wider timing', cost:[{wood:30,cord:10},{wood:60,cord:18},{wood:90,cord:28}] },
  sandals:{ name:'Sandals', levels:['Worn','Leather','Studded','Swift'], what:'Walk faster', cost:[{grain:25,cord:6},{grain:50,cord:12},{grain:80,cord:20}] },
  rope:   { name:'Lead rope', levels:['Three beasts','Four beasts','Five beasts','Seven beasts'], what:'Lead more animals at once', cost:[{wood:25,cord:12},{wood:55,cord:20},{wood:85,cord:32}] },
  sickle: { name:'Sickle and scoop', levels:['Bone','Copper','Bronze','Iron'], what:'More food, cord and pitch', cost:[{wood:30,grain:15},{wood:60,grain:35},{wood:90,grain:60}] },
};
export const ROPE_CAP = [3, 4, 5, 7];
export const FOLDS = [ { kinds:8, cost:null }, { kinds:16, cost:{wood:40} }, { kinds:24, cost:{wood:70} }, { kinds:30, cost:{wood:100} } ];

export const JOBS = {
  wood:'Fell gopher wood', pitch:'Draw pitch', grain:'Till the field', cord:'Twist flax', build:'Build the ark', tend:'Tend the beasts', watch:'Keep watch',
};
// arrive/leave in game years. "able" = strength relative to a grown son.
export const PEOPLE = [
  { id:'wife',    name:'Noah’s wife', arrive:0, able:1, job:'grain', ref:'Genesis 6:18', note:'She works beside you from the first year to the last.' },
  { id:'lamech',  name:'Lamech', arrive:0, leave:195, able:.8, job:'wood', ref:'Genesis 5:28-31', note:'Your father. He lives seven hundred seventy and seven years.' },
  { id:'japheth', name:'Japheth', arrive:118, able:1.15, job:'wood', ref:'Genesis 10:21', note:'Called the elder.' },
  { id:'shem',    name:'Shem', arrive:120, able:1.15, job:'build', ref:'Genesis 9:26', note:'“Blessed be the LORD God of Shem.”' },
  { id:'ham',     name:'Ham', arrive:122, able:1.15, job:'pitch', ref:'Genesis 9:24', note:'The younger son.' },
  { id:'japhethw',name:'Japheth’s wife', arrive:138, able:1, job:'cord', ref:'Genesis 7:13', note:'One of the three wives of his sons.' },
  { id:'shemw',   name:'Shem’s wife', arrive:140, able:1, job:'tend', ref:'Genesis 7:13', note:'One of the three wives of his sons.' },
  { id:'hamw',    name:'Ham’s wife', arrive:142, able:1, job:'grain', ref:'Genesis 7:13', note:'One of the three wives of his sons.' },
];

export const INTRO = [
  { ref:'Genesis 6:5', text:'And GOD saw that the wickedness of man was great in the earth.' },
  { ref:'Genesis 6:8', text:'But Noah found grace in the eyes of the LORD.' },
  { ref:'Genesis 6:13', text:'And God said unto Noah, The end of all flesh is come before me; for the earth is filled with violence through them.' },
  { ref:'Genesis 6:14', text:'Make thee an ark of gopher wood; rooms shalt thou make in the ark, and shalt pitch it within and without with pitch.' },
  { ref:'Genesis 6:19', text:'And of every living thing of all flesh, two of every sort shalt thou bring into the ark, to keep them alive with thee.' },
];

export const CHRONICLE = [
  { y:40, title:'Violence spreads', ref:'Genesis 6:11', text:'The earth also was corrupt before God, and the earth was filled with violence.', note:'Raiders may now come against your yard. Stand near them and rebuke them.' },
  { y:80, title:'The decree', ref:'Genesis 6:3', text:'My spirit shall not always strive with man, for that he also is flesh: yet his days shall be an hundred and twenty years.', note:'One hundred and twenty years remain.' },
  { y:92, title:'Giants in the earth', ref:'Genesis 6:4', text:'There were giants in the earth in those days.', note:'Mighty men may walk with the raiders.' },
  { y:100, title:'Three sons', ref:'Genesis 5:32', text:'And Noah was five hundred years old: and Noah begat Shem, Ham, and Japheth.', note:'They will join the work when they are grown, about year 120.' },
  { y:120, title:'Sons of age', ref:'Genesis 7:7', text:'And Noah went in, and his sons, and his wife, and his sons’ wives with him, into the ark.', note:'Your sons can work now. Set their tasks under Family.' },
  { y:140, title:'Wives for his sons', ref:'Genesis 6:18', text:'Thou shalt come into the ark, thou, and thy sons, and thy wife, and thy sons’ wives with thee.', note:'Eight souls are now gathered to the work.' },
  { y:170, title:'The sky is changing', ref:'Hebrews 11:7', text:'By faith Noah, being warned of God of things not seen as yet, moved with fear, prepared an ark to the saving of his house.', note:'Thirty years remain.' },
  { y:195, title:'Lamech is gathered to his fathers', ref:'Genesis 5:31', text:'And all the days of Lamech were seven hundred seventy and seven years: and he died.', note:'Five years remain.' },
  { y:199, title:'Methuselah dies', ref:'Genesis 5:27', text:'And all the days of Methuselah were nine hundred sixty and nine years: and he died.', note:'By the numbers of Genesis he died in the year of the flood. One year remains.' },
];

export const LIBERTIES = [
  'Genesis does not say how long the ark took to build. The game starts 200 years before the flood, when Noah was 400.',
  'Genesis says the creatures would come to Noah (6:20). Tracking, trading and breeding are added for play. Beasts are always taken alive, because flesh was not given for food until after the flood (9:3).',
  'The sons of Lamech of Cain’s line, Jabal, Jubal and Tubal-cain (4:20-22), lived earlier. Here their peoples keep camps and trade with you.',
  'The 30 kinds stand for every kind. The ark keeps the true proportions of 300 by 50 by 30 cubits, at reduced size.',
  'The wives of Noah and his sons are not named in Genesis, so they are not named here.',
  'Clean beasts were taken by sevens (7:2). Reaching seven of each clean kind is an extra honour, not a requirement.',
];
