"""Level 2 lessons: speaking and understanding daily English (ages 5 to 7).

A lesson is a list of steps. In every question the FIRST choice is the right
one; the app shuffles them. Pictures use the names in build_learning_assets.py,
plus "scene:<place>|<picture>@x,y,size|..." for composed ones (0-100 units).
"""

def spell(word, pic): return dict(type="spell", word=word, picture=pic)
def build(sentence, pic): return dict(type="build", sentence=sentence, picture=pic)
def page(text, pic): return dict(type="page", text=text, picture=pic)
def speak(text, pic, **more):
    """The child says the line out loud. cue/by: what someone says first.
    recall: the line stays hidden until the child asks for help. tip: extra instruction."""
    return dict(type="speak", text=text, picture=pic, **more)
def ask(question, *texts, pic=None, then=None):
    return dict(type="ask", ask=question, picture=pic, choices=[dict(text=t) for t in texts], then=then)
def pick(question, *pics, then=None):
    """Answers are pictures: (name, picture)."""
    return dict(type="ask", ask=question, picture=None, choices=[dict(text=t, picture=p) for t, p in pics], then=then)


# ---------------------------------------------------------------- spelling
def spelling(words, sentences):
    """words: (word, picture, two look-alikes). sentences: (sentence, picture)."""
    steps = [spell(w, p) for w, p, _ in words]
    steps += [ask("Read and tap.", w, *alike, pic=p, then=w) for w, p, alike in words[::-1][:3]]
    return steps + [build(s, p) for s, p in sentences]

SPELL = [
    spelling([("ship", "Ship", ("shop", "chip")), ("fish", "Fish", ("dish", "fist")), ("shell", "Spiral shell", ("shelf", "sell")),
              ("chick", "Baby chick", ("check", "chin"))],
             [("The fish swims to the ship.", "scene:sea|Ship@66,36,50|Fish@28,74,34"),
              ("I have a pretty shell.", "Spiral shell")]),
    spelling([("frog", "Frog", ("from", "flag")), ("star", "Star", ("stop", "stair")), ("drum", "Drum", ("drop", "dream")),
              ("crab", "Crab", ("crib", "grab"))],
             [("The frog has a drum.", "scene:grass|Frog@34,58,50|Drum@72,66,40"),
              ("The crab is on the sand.", "scene:beach|Crab@50,66,48")]),
    spelling([("moon", "Crescent moon", ("noon", "mood")), ("tree", "Deciduous tree", ("three", "free")),
              ("spoon", "Spoon", ("soon", "spot")), ("sheep", "Ewe", ("sleep", "ship"))],
             [("Three sheep sleep under a tree.", "scene:night|Deciduous tree@72,42,66|Ewe@18,74,28|Ewe@42,78,28|Ewe@66,80,28"),
              ("I see the moon at night.", "scene:night|Crescent moon@50,40,46")]),
    spelling([("cake", "Shortcake", ("lake", "cook")), ("kite", "Kite", ("kit", "bite")), ("bike", "Bicycle", ("bake", "like")),
              ("rose", "Rose", ("nose", "rope"))],
             [("I like to ride my bike.", "Man biking"), ("We made a cake for Mom.", "Birthday cake")]),
    spelling([("boat", "Sailboat", ("boot", "coat")), ("goat", "Goat", ("goal", "coat")), ("train", "Locomotive", ("rain", "tree")),
              ("snail", "Snail", ("nail", "snake"))],
             [("The goat is on the boat.", "scene:sea|Motor boat@50,64,70|Goat@50,34,38"),
              ("The train is very long.", "Locomotive")]),
]

# ------------------------------------------------------------------- where
def place(what, wpic, thing, tpic, spots, last):
    where = dict(on=f"{tpic}@50,68,56|{wpic}@50,30,38", under=f"{wpic}@50,82,30|{tpic}@50,38,64",
                 next=f"{tpic}@30,58,54|{wpic}@76,64,40", behind=f"{wpic}@62,42,46|{tpic}@44,62,56")
    where["in"] = f"{wpic}@50,34,42|{tpic}@50,68,60"
    name = dict(next="next to")
    pic = {s: "scene:room|" + where[s] for s in spots}
    line = {s: f"{name.get(s, s)} the {thing}" for s in spots}
    steps = []
    for s in spots:
        others = [o for o in spots if o != s]
        steps.append(ask(f"Where is the {what}?", line[s], *[line[o] for o in others], pic=pic[s],
                         then=f"The {what} is {line[s]}."))
    for s in spots[:2]:
        steps.append(pick(f"The {what} is {line[s]}.", *[(line[o], pic[o]) for o in [s] + [o for o in spots if o != s]]))
    steps.append(build(f"The {what} is {line[last]}.", pic[last]))
    steps += [speak(f"The {what} is {line[s]}.", pic[s]) for s in spots[:2]]
    return steps

WHERE = [
    place("cat", "Cat", "chair", "Chair", ["under", "next", "on"], "under") ,
    place("rabbit", "Rabbit", "box", "Package", ["in", "next", "behind"], "behind"),
]

# ------------------------------------------------------------------- doing
def doing(*items):
    steps = []
    for i, (line, pic) in enumerate(items):
        others = [items[(i + 1) % len(items)], items[(i + 2) % len(items)]]
        if i % 2 == 0:
            q = "What is he doing?" if line.startswith("He") else "What is she doing?"
            # Same he/she in every choice, so the action has to be read.
            who = line.split()[0]
            steps.append(ask(q, line, *[f"{who} {o.split(' ', 1)[1]}" for o, _ in others], pic=pic, then=line))
        else:
            steps.append(pick(line, (line, pic), *others))
    return steps + [build(*items[1])] + [speak(*items[i]) for i in (0, 2, 3)]

DOING = [
    doing(("He is running.", "Man running"), ("She is swimming.", "Woman swimming"),
          ("She is dancing.", "Woman dancing"), ("He is climbing.", "Man climbing")),
    doing(("She is painting.", "Woman artist"), ("He is cooking.", "Man cook"),
          ("He is riding a bike.", "Man biking"), ("She is singing.", "Woman singer")),
    doing(("He is rowing a boat.", "Man rowing boat"), ("She is teaching.", "Woman teacher"),
          ("She is playing with a ball.", "Woman bouncing ball"), ("He is walking.", "Man walking")),
]

# --------------------------------------------------------------- opposites
def opposites(*pairs):
    """pairs: (word, picture, sentence, opposite, picture, sentence)."""
    steps, words = [], [w for p in pairs for w in (p[0], p[3])]
    for i, (a, pa, sa, b, pb, sb) in enumerate(pairs):
        other = pairs[(i + 1) % len(pairs)]
        steps += [page(sa, pa), page(sb, pb),
                  ask(f"What is the opposite of {a}?", b, other[0], other[3], then=sb)]
    a, pa, _, b, pb, _ = pairs[0]
    steps.append(pick(f"Which one is {b}?", (b, pb), (a, pa), (pairs[1][0], pairs[1][1])))
    return steps + [build(pairs[1][2], pairs[1][1]), speak(pairs[0][2], pairs[0][1]), speak(pairs[2][5], pairs[2][4])]

OPPOSITES = [
    opposites(("big", "Elephant", "The elephant is big.", "small", "Mouse", "The mouse is small."),
              ("hot", "Fire", "The fire is hot.", "cold", "Ice", "The ice is cold."),
              ("fast", "Racing car", "The car is fast.", "slow", "Snail", "The snail is slow.")),
    opposites(("day", "Sun behind small cloud", "The sun is out in the day.", "night", "Night with stars", "The stars are out at night."),
              ("hard", "Rock", "The rock is hard.", "soft", "Teddy bear", "The teddy bear is soft."),
              ("old", "Old man", "Grandpa is old.", "young", "Baby", "The baby is young.")),
    opposites(("open", "Open book", "The book is open.", "closed", "Closed book", "The book is closed."),
              ("up", "Balloon", "The balloon goes up.", "down", "Parachute", "The parachute comes down."),
              ("sweet", "Candy", "The candy is sweet.", "sour", "Lemon", "The lemon is sour.")),
]

# ---------------------------------------------------------------- one, many
def many(*items):
    """items: (one, many, picture, how many)."""
    nums = {1: "one", 2: "two", 3: "three", 4: "four", 5: "five"}
    grid = {1: [(50, 50, 60)], 2: [(28, 50, 46), (72, 50, 46)], 3: [(50, 28, 42), (26, 70, 42), (74, 70, 42)],
            4: [(28, 28, 40), (72, 28, 40), (28, 74, 40), (72, 74, 40)],
            5: [(24, 28, 34), (76, 28, 34), (50, 52, 34), (24, 78, 34), (76, 78, 34)]}
    draw = lambda pic, n: "scene:grass|" + "|".join(f"{pic}@{x},{y},{s}" for x, y, s in grid[n])
    say = lambda one, more, n: f"There is one {one}." if n == 1 else f"There are {nums[n]} {more}."
    steps = []
    for i, (one, more, pic, n) in enumerate(items):
        wrong = 1 if n > 1 else 3
        third = 2 if n != 2 else 4
        if i % 2 == 0:
            steps.append(ask("What do you see?", say(one, more, n), say(one, more, wrong), say(one, more, third),
                             pic=draw(pic, n), then=say(one, more, n)))
        else:
            steps.append(pick(say(one, more, n), *[(say(one, more, k), draw(pic, k)) for k in (n, wrong, third)]))
    return steps + [build(say(o, m, n), draw(p, n)) for o, m, p, n in items[1:2]] \
        + [speak(say(o, m, n), draw(p, n)) for o, m, p, n in items[2:4]]

MANY = [
    many(("cat", "cats", "Cat", 3), ("dog", "dogs", "Dog", 1), ("duck", "ducks", "Duck", 5), ("tree", "trees", "Deciduous tree", 2)),
    many(("fish", "fish", "Fish", 4), ("child", "children", "Child", 2), ("mouse", "mice", "Mouse", 3), ("box", "boxes", "Package", 1)),
]

# --------------------------------------------------------------- yes or no
def yes_no(*items):
    """items: (question, picture, True or False, full answer)."""
    return [ask(q, *(("Yes", "No") if yes else ("No", "Yes")), pic=p, then=answer) for q, p, yes, answer in items] \
        + [build(items[0][3], items[0][1]), speak(items[1][3], items[1][1]), speak(items[5][3], items[5][1])]

YES_NO = [
    yes_no(("Can a fish swim?", "Fish", True, "A fish can swim."), ("Can a cow fly?", "Cow", False, "A cow can not fly."),
           ("Is the sun cold?", "Sun", False, "The sun is hot."), ("Is an elephant big?", "Elephant", True, "An elephant is big."),
           ("Can a bird read?", "Bird", False, "A bird can not read."), ("Do we sleep at night?", "Person in bed", True, "We sleep at night.")),
    yes_no(("Do we eat with a spoon?", "Spoon", True, "We eat with a spoon."), ("Is a banana blue?", "Banana", False, "A banana is yellow."),
           ("Can a rabbit jump?", "Rabbit", True, "A rabbit can jump."), ("Does a car have legs?", "Automobile", False, "A car has wheels."),
           ("Is ice hot?", "Ice", False, "Ice is cold."), ("Do we wear shoes on our feet?", "Running shoe", True, "We wear shoes on our feet.")),
]

# ----------------------------------------------------------------- talking
def talk(title, by, who, pic, *turns):
    """A daily conversation. turns: (they say, right reply, wrong, wrong[, tip]).

    First the child finds the right reply and says it. Then the whole talk
    happens again and the child answers from memory."""
    steps = []
    for they, reply, bad1, bad2, *tip in turns:
        q = ask(they, reply, bad1, bad2, pic=pic, then=reply)
        q.update(by=by, who=who)
        steps += [q, speak(reply, pic, cue=they, by=by, who=who)]
    steps.append(dict(type="page", text="Now let's talk! You answer.", picture=pic))
    for they, reply, *_ in turns:
        tip = next((t[4] for t in turns if t[0] == they and len(t) > 4), None)
        steps.append(speak(reply, pic, cue=they, by=by, who=who, recall=True, tip=tip))
    return title, steps


TALK = [
    talk("A New Friend", "friend", "Girl", "scene:grass|Girl@30,60,46|Boy@70,60,46",
         ("What is your name?", "My name is Pip.", "It is red.", "I like cake.", "Say your own name."),
         ("How are you?", "I am fine, thank you.", "It is a cat.", "I am a chair."),
         ("And how old are you?", "I am six years old.", "I am hungry.", "It is a dog.", "Say your own age."),
         ("Do you want to play?", "Yes, let's play!", "It is Monday.", "Good night.")),
    talk("Good Morning", "woman", "Woman", "scene:room|Woman@32,54,50|Cooking@72,68,42",
         ("Good morning! Did you sleep well?", "Yes, I did.", "It is my shoe.", "I am a bird."),
         ("Please brush your teeth.", "Okay, Mom.", "It is blue.", "Good night."),
         ("What do you want for breakfast?", "I want an egg, please.", "I want to sleep.", "It is a car."),
         ("Are you ready for school?", "Yes, I am ready.", "No, it is a cat.", "I like red.")),
    talk("At School", "woman", "Woman teacher", "scene:room|Woman teacher@36,50,60|Books@78,72,36",
         ("Good morning, class!", "Good morning, teacher.", "Good night, Mom.", "Happy birthday!"),
         ("Where is your book?", "It is in my bag.", "It is raining.", "She is my sister."),
         ("Do you understand?", "No, please say it again.", "It is a ball.", "I am six years old."),
         ("What do you need?", "May I have a pencil, please?", "I can swim.", "It is hot today.")),
    talk("Let's Play", "friend", "Boy", "scene:grass|Boy@32,58,48|Soccer ball@70,74,34",
         ("Can I play with you?", "Yes, come and play!", "It is a tree.", "I am in bed."),
         ("It is your turn.", "Thank you. Watch me!", "Good morning.", "It is my nose."),
         ("Oh no! I fell down.", "Are you okay?", "Happy birthday!", "I like rice."),
         ("I have to go home now.", "Okay, see you tomorrow!", "It is yellow.", "I am a teacher.")),
    talk("At the Shop", "man", "Man", "scene:room|Man@30,50,50|Red apple@64,72,28|Red apple@84,72,28",
         ("Hello! Can I help you?", "Yes, I want some apples, please.", "I am six years old.", "It is night."),
         ("How many apples do you want?", "Four apples, please.", "It is my bag.", "They are red."),
         ("Here you are.", "Thank you very much.", "I am sorry.", "Good morning."),
         ("Do you want a bag?", "No, thank you.", "It is a dog.", "I am fine.")),
    talk("Dinner Time", "woman", "Woman", "scene:room|Pot of food@50,56,56|Spoon@82,70,28",
         ("Dinner is ready!", "I am coming!", "It is a pen.", "Good morning."),
         ("Do you want some rice?", "Yes, please.", "I am a boy.", "It is my hat."),
         ("Do you want some more?", "No, thank you. I am full.", "Yes, it is a car.", "It is cold."),
         ("Did you like the food?", "Yes, it was yummy!", "It is in my bag.", "I am sleepy.")),
    talk("At the Doctor", "man", "Man health worker", "scene:room|Man health worker@34,50,56|Face with thermometer@76,66,36",
         ("What is wrong today?", "My tummy hurts.", "My bag is red.", "I like to run."),
         ("Do you feel hot?", "Yes, I feel hot.", "No, I am a doctor.", "It is a bus."),
         ("Open your mouth, please.", "Okay, doctor.", "Good night, Mom.", "It is open."),
         ("You will feel better soon.", "Thank you, doctor.", "I am sorry.", "It is my turn.")),
    talk("Visiting Grandma", "woman", "Old woman", "scene:room|Old woman@34,52,52|Cookie@74,72,32",
         ("Come in, my dear!", "Hello, Grandma!", "Good night, teacher.", "It is a door."),
         ("How was school today?", "It was fun.", "It is my nose.", "I am a book."),
         ("What did you do at school?", "I drew a picture.", "I am seven.", "It is raining."),
         ("Would you like some juice?", "Yes, please. I am thirsty.", "No, I am a cat.", "It is on the bed.")),
    talk("On the Phone", "man", "Man", "scene:room|Mobile phone@66,54,54|Man@28,56,42",
         ("Who is calling me?", "Hello, Dad! It is me.", "It is a phone.", "This is my foot."),
         ("What are you doing?", "I am reading a book.", "I am a book.", "It is green."),
         ("Where is Mom?", "She is in the kitchen.", "She is a banana.", "He is my brother."),
         ("I will be home soon.", "Okay, see you soon!", "I was hungry.", "Happy birthday!")),
    talk("Being Kind", "friend", "Girl", "scene:room|Girl@32,56,48|Crayon@72,68,38",
         ("Oh no! You broke my crayon.", "I am sorry.", "You are welcome.", "Good morning."),
         ("Can you help me clean up?", "Yes, I can help you.", "Yes, it is a ruler.", "I am a girl."),
         ("Can I use your pencil?", "Yes, here you are.", "It is five.", "I am cold."),
         ("Thank you for the help!", "You are welcome.", "I am sorry.", "Good night.")),
    talk("Going Out", "woman", "Woman", "scene:room|Coat@32,54,52|Running shoe@72,72,38",
         ("It is cold outside.", "I need my coat.", "I need my spoon.", "I am a cloud."),
         ("Where did you put your shoes?", "They are under the bed.", "They are my friends.", "I am in the car."),
         ("Can you put them on?", "Can you help me, please?", "They are blue.", "It is my book."),
         ("Let's go!", "Wait for me, please!", "It is a tooth.", "Good night, Dad.")),
    talk("Bedtime", "woman", "Woman", "scene:night|Bed@50,68,62|Crescent moon@76,22,28",
         ("It is time for bed.", "Can I have a story, please?", "Can I have a car, please?", "Good morning, Mom."),
         ("What story do you want?", "The story about the rabbit.", "The bus is big.", "I want some rice."),
         ("Are you sleepy?", "Yes, I am very sleepy.", "Yes, I am very cold.", "No, it is a pillow."),
         ("Good night. Sleep well!", "Good night, Mom. I love you.", "Good morning, teacher.", "See you at school.")),
    talk("How Do You Feel?", "friend", "Girl", "scene:none|Grinning face with smiling eyes@28,50,46|Crying face@72,50,46",
         ("How do you feel today?", "I am happy.", "I am a bus.", "It is a spoon.", "Say how you feel."),
         ("I feel sad today.", "Why are you sad?", "What color is it?", "Good night, Dad."),
         ("I can not find my cat.", "I can help you look.", "I can eat an egg.", "It is my shoe."),
         ("There she is! I am happy now.", "I am happy too!", "I am a tree.", "It is raining.")),
    talk("Food I Like", "friend", "Boy", "scene:none|Mango@28,36,42|Cheese wedge@72,36,42|Cooked rice@50,72,46",
         ("What food do you like?", "I like mangoes.", "I like shoes.", "I am at school.", "Say the food you like."),
         ("Do you like to eat carrots?", "No, I do not like carrots.", "No, I am not a carrot.", "Yes, it is Monday."),
         ("I like cheese. Do you?", "Yes, I like cheese too.", "Yes, I am in bed.", "It is on the chair."),
         ("Do you want to share my lunch?", "Yes, please. That is kind.", "Good night, teacher.", "It is a blue car.")),
    talk("At the Park", "man", "Man", "scene:grass|Deciduous tree@74,42,60|Man@30,62,46",
         ("We are at the park!", "Can I go on the swing?", "Can I go to bed?", "This is my tooth."),
         ("Yes. Hold on tight!", "Push me, please!", "Eat me, please!", "It is a book."),
         ("Do you want to go higher?", "No, that is too high.", "No, that is my rice.", "I am a kite."),
         ("It is time to go home.", "Can we stay a little longer?", "Can we eat the tree?", "Good morning, teacher.")),
    talk("On the Bus", "woman", "Woman", "scene:grass|Bus@50,56,66",
         ("Here comes our bus!", "Where are we going?", "What is my name?", "I am a wheel."),
         ("We are going to the zoo.", "Is it far?", "Is it a sock?", "I am sorry."),
         ("It is not far. Sit down, please.", "Can I sit by the window?", "Can I sit on the moon?", "It is my turn."),
         ("What can you see?", "I can see a big red car.", "I can see with my foot.", "I am eight.", "Say what you can see.")),
    talk("I Need Help", "woman", "Woman teacher", "scene:room|Woman teacher@30,52,54|Glass of milk@74,68,38",
         ("Hello. Do you need some help?", "Yes, please. I need help.", "Yes, I am a door.", "It is Friday."),
         ("What do you need?", "I can not open my milk.", "I can not open the sky.", "She is my mom."),
         ("Let me do it for you.", "Thank you for helping me.", "I am sorry I am late.", "It is a rabbit."),
         ("Do you need anything else?", "Where is the bathroom, please?", "Where is my nose, please?", "I like Monday.")),
    talk("My Family", "friend", "Girl", "Man:Woman:Boy:Girl",
         ("Who is this in the picture?", "This is my family.", "This is my pencil.", "It is very hot."),
         ("Do you have a brother?", "Yes, I have one brother.", "Yes, I have one tail.", "No, it is a cake."),
         ("Who cooks at your home?", "My mom and dad cook.", "My shoes and socks cook.", "The cat is under the bed."),
         ("Your family looks so nice!", "Thank you. I love them.", "Thank you. I ate them.", "Good night.")),
    talk("Happy Birthday!", "friend", "Boy", "scene:room|Birthday cake@36,60,54|Balloon@76,38,42",
         ("Today is my birthday!", "Happy birthday to you!", "Good night to you!", "It is my foot."),
         ("I am seven now. Come in!", "This gift is for you.", "This nose is for you.", "I am in the car."),
         ("Oh, thank you! What is it?", "Open it and see!", "Close your bed!", "It is raining."),
         ("It is a kite! I love it!", "Let's fly it together!", "Let's eat it together!", "I am sleepy.")),
    talk("Hot and Cold Days", "woman", "Woman", "scene:grass|Sun@72,28,40|Ice@30,66,42",
         ("It is very hot today.", "Can I have some cold water?", "Can I have a hot coat?", "It is my sister."),
         ("Here is your water. Drink slowly.", "That is better. Thank you.", "That is a horse. Thank you.", "I am a teacher."),
         ("What do you want to wear?", "I want to wear my hat.", "I want to wear my soup.", "It is on Monday.", "Say what you want to wear."),
         ("Look! Now it is raining.", "Let's go inside!", "Let's eat the rain!", "Happy birthday!")),
    talk("At the Zoo", "man", "Man", "scene:grass|Lion@30,58,46|Monkey@72,60,44",
         ("Look over there! What is that?", "It is a big lion.", "It is a big spoon.", "I am fine, thank you."),
         ("What is the monkey doing?", "It is eating a banana.", "It is reading a bus.", "She is my teacher."),
         ("Which animal do you like best?", "I like the elephant best.", "I like the window best.", "It is time for bed.", "Say the animal you like."),
         ("Can we feed the animals?", "No, we can only look.", "No, we can only fly.", "Yes, I am a boy.")),
    talk("Getting Dressed", "man", "Man", "scene:room|T-shirt@30,46,42|Jeans@70,46,42|Socks@50,78,32",
         ("Do you want the green shirt or the blue shirt?", "The green one, please.", "The big moon, please.", "I am six years old."),
         ("Where are your socks?", "I can not find them.", "I can not eat them.", "It is a good story."),
         ("Look under your bed.", "Here they are!", "Here is the bus!", "Good night, Dad."),
         ("You look very nice today.", "Thank you, Dad. I am ready.", "Sorry, Dad. I am a shoe.", "It is a fish.")),
    talk("In the Kitchen", "woman", "Woman", "scene:room|Woman@28,52,48|Egg@64,72,26|Bread@82,68,32",
         ("I am making lunch.", "Can I help you, Mom?", "Can I hide you, Mom?", "It is a train."),
         ("Yes! First, wash your hands.", "My hands are clean now.", "My hands are asleep now.", "I am in the garden."),
         ("Be careful. The pot is hot.", "I will not touch it.", "I will wear it.", "It is my birthday."),
         ("Can you put the spoons on the table?", "Yes. How many do we need?", "Yes. How old is the spoon?", "No, I am a table.")),
    talk("My Little Cat", "friend", "Girl", "scene:room|Cat@52,58,60",
         ("Is this your cat?", "Yes, her name is Mimi.", "Yes, her name is Table.", "No, it is raining."),
         ("Can I touch her?", "Yes, but be gentle.", "Yes, but be a car.", "I am in the kitchen."),
         ("What does she like to eat?", "She likes to eat fish.", "She likes to eat books.", "He is at school."),
         ("She is sleeping now.", "Let's be very quiet.", "Let's be very loud.", "It is my pencil.")),
    talk("Let's Draw", "friend", "Boy", "scene:room|Artist palette@36,56,50|Pencil@74,62,40",
         ("What are you drawing?", "I am drawing a house.", "I am eating a house.", "It is Monday.", "Say what you like to draw."),
         ("What color is the door?", "The door is green.", "The door is hungry.", "I am very tired."),
         ("Can I use the red crayon?", "Wait a minute, please.", "Good night, please.", "She is my aunt."),
         ("Do you like my picture?", "Yes, it is beautiful!", "Yes, it is sleepy!", "I am under the bed.")),
    talk("Lost at the Shop", "woman", "Woman", "scene:room|Woman@32,54,50|Crying face@74,64,36",
         ("Are you okay? Why are you crying?", "I can not find my mom.", "I can not find my nose.", "I am a red bag."),
         ("Do not worry. I work here. What is your name?", "My name is Pip.", "My shoe is old.", "It is an apple.", "Say your own name."),
         ("What is your mom wearing?", "She is wearing a blue dress.", "She is wearing a blue bus.", "It is my dinner."),
         ("Look! Is that your mom?", "Yes! Thank you so much!", "Yes! It is a kite!", "No, I am full.")),
    talk("Crossing the Road", "man", "Man", "scene:grass|Man@28,58,46|Automobile@70,64,46",
         ("We have to stop at the road.", "I will hold your hand.", "I will hold the moon.", "I like cheese."),
         ("Look left and look right.", "I can see a car coming.", "I can see a cake sleeping.", "It is my book."),
         ("Can we cross now?", "No, we have to wait.", "No, we have to swim.", "Yes, it is a pen."),
         ("The road is clear now.", "Okay, let's walk together.", "Okay, let's sleep here.", "Good morning, Grandma.")),
    talk("Eating Out", "man", "Man cook", "scene:room|Man cook@30,50,52|Cooked rice@74,66,40",
         ("What would you like to eat today?", "I would like rice, please.", "I would like shoes, please.", "I am a chair.", "Say the food you want."),
         ("And what would you like to drink?", "Orange juice, please.", "Orange socks, please.", "It is very far."),
         ("The food is very hot.", "Okay, I will wait.", "Okay, I will fly.", "It is my brother."),
         ("Was the food good?", "Yes, I liked it very much.", "Yes, I wore it very much.", "No, it is Sunday.")),
    talk("My Cousins Are Here", "friend", "Boy", "scene:grass|House with garden@50,38,54|Girl@26,74,34|Boy@74,74,34",
         ("We came to see you!", "Hello! Please come in.", "Goodbye! Please go out.", "It is a tooth."),
         ("What do you want to play?", "Let's play hide and seek.", "Let's play good night.", "I want to be soup."),
         ("Okay! You count first.", "One, two, three, four, five!", "Red, blue, table, chair!", "I am not hungry."),
         ("That was fun! We have to go.", "Please come again soon!", "Please go to the moon!", "It is my sock.")),
    talk("Going on a Trip", "woman", "Woman", "scene:grass|Airplane@50,36,56|Backpack@50,78,32",
         ("We are going on a trip tomorrow!", "How will we go there?", "How old is the trip?", "It is my elbow."),
         ("We will go by plane.", "Wow! I like planes.", "Wow! I eat planes.", "I am a pencil."),
         ("What will you put in your bag?", "I will take my book.", "I will take my house.", "It is hot soup.", "Say what you want to take."),
         ("Go to sleep early tonight.", "Okay. I can not wait!", "Okay. I am a plane!", "Good morning, class.")),
]

# ------------------------------------------------------------- instructions
def follow(*items):
    """Pip gives an instruction and the child finds what it is about, then says two of them."""
    steps = [pick(line, *pics) for line, *pics in items]
    return steps + [speak(items[i][0], items[i][1][1]) for i in (0, 2, 4)]

FOLLOW = [
    follow(("Please wash your hands.", ("soap", "Soap"), ("book", "Orange book"), ("ball", "Soccer ball")),
           ("Put on your shoes.", ("shoes", "Running shoe"), ("spoon", "Spoon"), ("bed", "Bed")),
           ("Open the door, please.", ("door", "Door"), ("window", "Window"), ("box", "Package")),
           ("Drink your milk.", ("milk", "Glass of milk"), ("bread", "Bread"), ("egg", "Egg")),
           ("Turn off the light.", ("light", "Light bulb"), ("television", "Television"), ("clock", "Mantelpiece clock")),
           ("Pick up your bag.", ("bag", "Backpack"), ("coat", "Coat"), ("chair", "Chair"))),
    follow(("Brush your teeth, please.", ("toothbrush", "Toothbrush"), ("comb", "Hair pick"), ("broom", "Broom")),
           ("Give the bone to the dog.", ("bone", "Bone"), ("carrot", "Carrot"), ("fish", "Fish")),
           ("Close the window, please.", ("window", "Window"), ("door", "Door"), ("book", "Orange book")),
           ("Take an umbrella. It is raining.", ("umbrella", "Umbrella"), ("glasses", "Sunglasses"), ("cap", "Billed cap")),
           ("Let's clean the floor.", ("broom", "Broom"), ("pencil", "Pencil"), ("key", "Key")),
           ("Find something to eat.", ("banana", "Banana"), ("scissors", "Scissors"), ("shoe", "Running shoe"))),
]

# ----------------------------------------------------------------- riddles
RIDDLES = [
    [pick("I am long and yellow. Monkeys like me. What am I?", ("banana", "Banana"), ("lemon", "Lemon"), ("sun", "Sun")),
     pick("I have a very long nose. I am big and gray. What am I?", ("elephant", "Elephant"), ("mouse", "Mouse"), ("cow", "Cow")),
     pick("You open me and read me. What am I?", ("book", "Orange book"), ("door", "Door"), ("bag", "Backpack")),
     pick("I tell you the time. What am I?", ("clock", "Mantelpiece clock"), ("bell", "Bell"), ("key", "Key")),
     pick("I keep you dry in the rain. What am I?", ("umbrella", "Umbrella"), ("cap", "Billed cap"), ("kite", "Kite")),
     build("An elephant has a long nose.", "Elephant"), build("I can read a book.", "Orange book")],
    [pick("I have eight legs and I make a web. What am I?", ("spider", "Spider"), ("crab", "Crab"), ("bee", "Honeybee")),
     pick("I am white. I come from a cow. You drink me. What am I?", ("milk", "Glass of milk"), ("snow", "Snowflake"), ("egg", "Egg")),
     pick("I have two wheels. You ride me. What am I?", ("bike", "Bicycle"), ("bus", "Bus"), ("boat", "Sailboat")),
     pick("I have black and white stripes. What am I?", ("zebra", "Zebra"), ("panda", "Panda"), ("horse", "Horse")),
     pick("I fly to the moon. What am I?", ("rocket", "Rocket"), ("plane", "Airplane"), ("bird", "Bird")),
     build("A zebra has black and white stripes.", "Zebra"), build("A bee can make honey.", "Honeybee")],
]

# ----------------------------------------------------------------- stories
STORIES = [
    ("The Red Kite", "Kite", [
        page("Zara has a new kite.", "scene:grass|Girl@30,60,48|Kite@72,42,42"),
        page("The wind is strong. The kite goes up, up, up!", "scene:grass|Girl@22,74,36|Kite@70,22,34|Leaf fluttering in wind@42,34,20"),
        page("Oh no! The kite is in a tree.", "scene:grass|Deciduous tree@62,50,84|Kite@62,30,30|Girl@18,76,34"),
        page("Dad has a ladder. He gets the kite.", "scene:grass|Deciduous tree@74,48,80|Ladder@46,58,62|Man@20,70,42|Kite@72,24,26"),
        page("Thank you, Dad! Zara is happy.", "scene:grass|Man@32,58,48|Girl@66,64,42|Red heart@50,22,20"),
        pick("What does Zara have?", ("a kite", "Kite"), ("a ball", "Soccer ball"), ("a bike", "Bicycle")),
        ask("Where does the kite go?", "in a tree", "in a box", "under a bed", pic="scene:grass|Deciduous tree@62,50,84|Kite@62,30,30|Girl@18,76,34", then="The kite is in a tree."),
        pick("Who helps Zara?", ("Dad", "Man"), ("Grandma", "Old woman"), ("the dog", "Dog")),
        build("He gets the kite.", "Kite")]),
    ("Where Is Mimi?", "Cat", [
        page("Sami has a cat. Her name is Mimi.", "scene:room|Boy@30,56,50|Cat@72,64,42"),
        page("Where is Mimi? She is not on the bed.", "scene:room|Bed@60,60,66|Boy@18,64,36|Red question mark@60,22,22"),
        page("She is not under the chair.", "scene:room|Chair@60,54,64|Boy@18,64,36|Red question mark@60,14,20"),
        page("Look! Mimi is in the box.", "scene:room|Cat face@60,36,42|Package@60,70,52|Boy@18,64,36"),
        page("Mimi has three little kittens!", "scene:room|Cat@28,48,48|Cat face@58,72,26|Cat face@76,58,26|Cat face@86,82,26"),
        pick("Who is Mimi?", ("a cat", "Cat"), ("a girl", "Girl"), ("a bird", "Bird")),
        ask("Where is Mimi?", "in the box", "on the bed", "under the chair", pic="Cat", then="Mimi is in the box."),
        ask("How many kittens does Mimi have?", "three", "one", "five", pic="scene:room|Cat face@50,28,40|Cat face@26,70,40|Cat face@74,70,40", then="Mimi has three little kittens!"),
        build("Mimi is in the box.", "scene:room|Cat face@50,36,44|Package@50,70,56")]),
    ("Rain, Rain", "Umbrella with rain drops", [
        page("It is raining. Adam is sad.", "scene:rain|Boy@34,64,48|Cloud with rain@70,28,46"),
        page("Mom has a big umbrella.", "scene:rain|Woman@36,68,46|Umbrella@36,28,54"),
        page("Adam goes out. He jumps in the water. Splash!", "scene:rain|Boy@50,48,46|Sweat droplets@20,78,26|Droplet@78,78,24"),
        page("The rain stops. The sun comes out.", "scene:grass|Sun behind small cloud@50,36,54"),
        page("Look! A rainbow! Adam is happy.", "scene:grass|Rainbow@56,36,62|Boy@24,70,40"),
        ask("Why is Adam sad?", "It is raining.", "He is hungry.", "He lost his cat.", pic="Cloud with rain", then="It is raining."),
        pick("What does Mom have?", ("an umbrella", "Umbrella"), ("a hat", "Top hat"), ("a cake", "Birthday cake")),
        pick("What does Adam see in the sky?", ("a rainbow", "Rainbow"), ("the moon", "Crescent moon"), ("a kite", "Kite")),
        build("The sun comes out.", "Sun")]),
    ("The Big Carrot", "Carrot", [
        page("Rabbit is hungry. He sees a big carrot.", "scene:grass|Rabbit@28,62,46|Carrot@72,56,54"),
        page("He pulls and pulls. The carrot does not come out.", "scene:grass|Rabbit@36,62,46|Carrot@66,66,50|Sweat droplets@30,24,20"),
        page("Can I help you? says Mouse.", "scene:grass|Rabbit@66,56,50|Mouse@26,72,34"),
        page("They pull together. Pop! The carrot comes out.", "scene:grass|Mouse@16,74,28|Rabbit@40,62,42|Carrot@76,38,46|Collision@76,78,24"),
        page("Rabbit and Mouse eat the carrot together.", "scene:grass|Rabbit@24,60,44|Carrot@52,66,36|Mouse@80,70,32"),
        pick("What does Rabbit want to eat?", ("a carrot", "Carrot"), ("an apple", "Red apple"), ("bread", "Bread")),
        pick("Who helps Rabbit?", ("Mouse", "Mouse"), ("Cow", "Cow"), ("Duck", "Duck")),
        ask("What do they do at the end?", "They eat together.", "They go to school.", "They ride a bike.", pic="Carrot", then="They eat together."),
        build("They pull together.", "scene:grass|Mouse@22,72,32|Rabbit@50,60,44|Carrot@80,60,38")]),
    ("At the Beach", "Beach with umbrella", [
        page("Hana goes to the beach with Grandma.", "scene:beach|Old woman@32,56,42|Girl@66,64,38"),
        page("The sun is hot. The water is cold.", "scene:beach|Sun@74,22,32|Water wave@34,66,46"),
        page("She sees a little red crab.", "scene:beach|Girl@26,60,42|Crab@70,74,32"),
        page("She finds a pretty shell in the sand.", "scene:beach|Girl@26,56,42|Spiral shell@68,74,34"),
        page("Hana gives the shell to Grandma. What a good day!", "scene:beach|Girl@24,62,38|Spiral shell@50,64,22|Old woman@76,58,42"),
        ask("Where does Hana go?", "to the beach", "to school", "to the shop", pic="Girl", then="Hana goes to the beach with Grandma."),
        pick("What animal does she see?", ("a crab", "Crab"), ("a fish", "Fish"), ("a frog", "Frog")),
        pick("What does she give to Grandma?", ("a shell", "Spiral shell"), ("a flower", "Tulip"), ("a book", "Orange book")),
        build("The water is cold.", "Water wave")]),
    ("The Race", "Turtle", [
        page("Rabbit is fast. Turtle is slow.", "scene:grass|Rabbit@28,60,46|Turtle@72,68,44"),
        page("They have a race. Go!", "scene:grass|Rabbit@66,58,40|Turtle@20,70,38|Chequered flag@88,26,24"),
        page("Rabbit stops. He sleeps under a tree.", "scene:grass|Deciduous tree@40,44,80|Rabbit@70,74,34|Zzz@84,44,22"),
        page("Turtle walks and walks. He does not stop.", "scene:grass|Turtle@44,66,48|Dashing away@14,72,20"),
        page("Turtle wins the race! Good job, Turtle!", "scene:grass|Turtle@50,68,50|Trophy@50,26,36"),
        ask("Who is fast?", "Rabbit", "Turtle", "Snail", pic="Chequered flag", then="Rabbit is fast. Turtle is slow."),
        ask("What does Rabbit do?", "He sleeps.", "He swims.", "He runs.", pic="Rabbit", then="Rabbit stops. He sleeps under a tree."),
        pick("Who wins the race?", ("Turtle", "Turtle"), ("Rabbit", "Rabbit"), ("Dog", "Dog")),
        build("He does not stop.", "Turtle")]),
    ("The Little Seed", "Seedling", [
        page("Ali has a little seed.", "scene:grass|Boy@36,58,48|Chestnut@72,70,22"),
        page("He puts the seed in a pot. He gives it water.", "scene:grass|Boy@26,58,44|Bucket@70,70,38|Droplet@70,28,24"),
        page("The sun is warm. A little plant comes up.", "scene:grass|Sun@76,22,34|Seedling@44,70,42"),
        page("The plant grows and grows.", "scene:grass|Seedling@24,76,30|Herb@66,58,58"),
        page("Now it is a big yellow sunflower!", "scene:grass|Sunflower@62,46,70|Boy@20,72,36"),
        ask("What does Ali give the seed?", "water", "milk", "rice", pic="Seedling", then="He gives it water."),
        ask("What comes up?", "a little plant", "a big dog", "a red car", pic="Sun", then="A little plant comes up."),
        pick("What is it at the end?", ("a sunflower", "Sunflower"), ("a rose", "Rose"), ("a tree", "Deciduous tree")),
        build("The plant grows and grows.", "Herb")]),
    ("Time for Bed", "Crescent moon", [
        page("It is night. The moon is in the sky.", "scene:night|Crescent moon@64,32,42|House@32,72,42"),
        page("Omar takes a bath.", "scene:room|Bathtub@50,62,64|Bubbles@74,26,30"),
        page("He brushes his teeth.", "scene:room|Boy@36,56,52|Toothbrush@74,56,40"),
        page("Mom reads him a story.", "scene:room|Woman@28,52,46|Boy@72,58,42|Open book@50,82,30"),
        page("Good night, Omar. Sleep well!", "scene:night|Person in bed@50,66,66|Crescent moon@78,22,26|Star@22,20,16"),
        ask("When does Omar go to bed?", "at night", "in the morning", "at lunch", pic="Crescent moon", then="It is night. The moon is in the sky."),
        pick("What does Omar brush?", ("his teeth", "Tooth"), ("his shoes", "Running shoe"), ("his cat", "Cat")),
        ask("Who reads the story?", "Mom", "Dad", "Omar", pic="Open book", then="Mom reads him a story."),
        build("He brushes his teeth.", "Toothbrush")]),
]

# --------------------------------------------------------- Islamic manners
# Everyday manners that Muslim families share, in simple English. Arabic
# phrases are spelled one way only, because the voice looks them up by word
# (ARABIC in build_learning_assets.py) and the speech check skips them.
MANNERS = [
    ("Say Salam", [
        page("When we meet, we say Assalamu alaikum.", "scene:grass|Girl@30,60,46|Boy@70,60,46"),
        page("It means: peace be upon you.", "Dove"),
        page("Then our friend says Wa alaikum assalam.", "scene:grass|Boy@50,58,54"),
        ask("What do we say when we meet?", "Assalamu alaikum.", "Good night.", "I am sorry.", pic="Waving hand", then="When we meet, we say Assalamu alaikum."),
        ask("Your friend says salam to you. What do you say?", "Wa alaikum assalam.", "Happy birthday!", "It is a cat.", pic="Boy", then="Wa alaikum assalam."),
        speak("Assalamu alaikum, Grandma!", "Old woman"), speak("I say salam to my friends.", "scene:grass|Girl@30,60,46|Boy@70,60,46"),
        build("We say salam to our friends.", "Waving hand")]),
    ("Time to Eat", [
        page("First, Zara washes her hands.", "Soap"),
        page("She says Bismillah before she eats.", "Pot of food"),
        page("She eats with her right hand.", "Cooked rice"),
        page("At the end, she says Alhamdulillah.", "Palms up together"),
        ask("What does Zara do first?", "She washes her hands.", "She goes to bed.", "She rides a bike.", pic="Soap", then="First, Zara washes her hands."),
        ask("What do we say before we eat?", "Bismillah.", "Good night.", "See you soon.", pic="Pot of food", then="We say Bismillah before we eat."),
        ask("What do we say after we eat?", "Alhamdulillah.", "Good morning.", "I am sorry.", pic="Palms up together", then="We say Alhamdulillah after we eat."),
        speak("I say Bismillah before I eat.", "Pot of food"), speak("I eat with my right hand.", "Cooked rice"),
        build("I eat with my right hand.", "Cooked rice")]),
    ("Thank You, Allah", [
        page("Look at the sun and the trees.", "scene:grass|Sun@74,24,34|Deciduous tree@34,54,60"),
        page("Allah made the sun, the trees and us.", "scene:grass|Man@30,58,46|Girl@68,64,42"),
        page("We say Alhamdulillah. It means: all praise is for Allah.", "Palms up together"),
        ask("Who made the sun and the trees?", "Allah", "my teacher", "the cat", pic="Sun", then="Allah made the sun and the trees."),
        ask("How do we thank Allah?", "We say Alhamdulillah.", "We say good night.", "We close the door.", pic="Palms up together", then="We say Alhamdulillah."),
        speak("Alhamdulillah for my family.", "Man:Woman:Boy:Girl"), speak("Thank you, Allah, for my home.", "House with garden"),
        build("Allah made the sun.", "Sun")]),
    ("Kind Words", [
        page("Ali gives Hana a flower.", "scene:grass|Boy@28,58,44|Tulip@52,62,32|Girl@76,58,44"),
        page("Hana says JazakAllah khair.", "scene:grass|Girl@50,58,54"),
        page("It means: may Allah give you good.", "Red heart"),
        page("A smile is a good thing too!", "Smiling face with smiling eyes"),
        ask("What does Hana say?", "JazakAllah khair.", "Go away!", "I am hungry.", pic="Tulip", then="Hana says JazakAllah khair."),
        ask("What can we give to everyone?", "a smile", "a bus", "an elephant", pic="scene:grass|Girl@30,60,46|Boy@70,60,46", then="We can give a smile to everyone."),
        speak("JazakAllah khair for your help.", "Tulip"), speak("I like to say kind words.", "Red heart"),
        build("I say kind words.", "Red heart")]),
    ("Helping Mom and Dad", [
        page("Mom is tired today.", "scene:room|Woman@34,54,50|Broom@74,52,52"),
        page("Omar helps her clean the room.", "scene:room|Boy@34,58,48|Broom@74,52,52"),
        page("He speaks softly to Mom and Dad.", "scene:room|Woman@24,54,40|Boy@50,64,36|Man@76,54,40"),
        page("Allah loves it when we are good to our parents.", "Red heart"),
        ask("Who is tired?", "Mom", "Omar", "the cat", pic="Broom", then="Mom is tired today."),
        ask("How does Omar help?", "He cleans the room.", "He goes to sleep.", "He eats a cake.", pic="Boy", then="Omar helps her clean the room."),
        ask("Dad calls you. What do you say?", "Yes, Dad. I am coming!", "No, I will not come!", "It is a ball.", pic="Man", then="Yes, Dad. I am coming!"),
        speak("Can I help you, Mom?", "Woman"), speak("I love my mom and dad.", "Man:Woman:Boy:Girl"),
        build("I help my mom and dad.", "Broom")]),
    ("Sharing", [
        page("Sara has two apples. Her friend has no food.", "scene:grass|Red apple@30,66,36|Red apple@70,66,36"),
        page("Sara gives one apple to her friend.", "scene:grass|Girl@28,58,44|Red apple@52,68,26|Girl@76,58,44"),
        page("Now they are both happy.", "scene:grass|Girl@30,60,46|Girl@70,60,46"),
        page("We share with our neighbors too.", "House with garden"),
        ask("How many apples does Sara have?", "two", "ten", "six", pic="scene:grass|Red apple@30,66,36|Red apple@70,66,36", then="Sara has two apples."),
        ask("What does Sara do?", "She shares.", "She hides.", "She sleeps.", pic="Red apple", then="Sara gives one apple to her friend."),
        speak("Do you want some of my food?", "Red apple"), speak("I like to share my toys.", "Teddy bear"),
        build("We share with our friends.", "Red apple")]),
    ("Telling the Truth", [
        page("Adam plays ball in the house. Crash!", "scene:room|Boy@28,56,46|Soccer ball@56,78,26|Collision@78,56,34"),
        page("A cup falls down. It breaks.", "scene:room|Teacup without handle@44,64,40|Collision@72,68,34"),
        page("Adam tells Mom the truth. I did it. I am sorry.", "scene:room|Woman@30,54,48|Boy@70,62,42"),
        page("Mom is not angry. She is proud of him.", "scene:room|Woman@32,54,48|Boy@68,62,42|Red heart@50,24,22"),
        ask("What breaks?", "a cup", "a bed", "a car", pic="Collision", then="A cup falls down. It breaks."),
        ask("What does Adam say?", "I did it. I am sorry.", "The cat did it!", "It is raining.", pic="Boy", then="Adam tells Mom the truth."),
        ask("Is it good to tell the truth?", "yes", "no", "never", pic="Thumbs up", then="It is good to tell the truth."),
        speak("I am sorry. It was me.", "Boy"), speak("I always tell the truth.", "Thumbs up"),
        build("I tell the truth.", "Thumbs up")]),
    ("Clean and Tidy", [
        page("Muslims like to be clean.", "Bubbles"),
        page("We wash before we pray.", "Droplet"),
        page("We brush our teeth and wear clean clothes.", "scene:room|Toothbrush@32,52,44|T-shirt@70,52,46"),
        page("We put our toys away.", "scene:room|Teddy bear@34,58,46|Soccer ball@72,66,38"),
        ask("What do we do before we pray?", "We wash.", "We eat cake.", "We play ball.", pic="Droplet", then="We wash before we pray."),
        ask("Where do we put our toys?", "in the box", "in the soup", "on the road", pic="Teddy bear", then="We put our toys away."),
        speak("My hands and face are clean.", "Soap"), speak("I put my toys away.", "Teddy bear"),
        build("We wash before we pray.", "Droplet")]),
    ("MashaAllah, InshaAllah", [
        page("Hana draws a beautiful picture.", "scene:room|Girl@32,56,48|Artist palette@74,60,42"),
        page("Dad says MashaAllah! It is lovely.", "scene:room|Man@34,54,50|Red heart@72,46,30"),
        page("Can we go to the park tomorrow?", "scene:grass|Girl@30,64,44|Deciduous tree@72,46,60"),
        page("Dad says InshaAllah. It means: if Allah wills.", "scene:grass|Man@50,58,54"),
        ask("We see something beautiful. What do we say?", "MashaAllah!", "Go away!", "Good night.", pic="Rose", then="MashaAllah!"),
        ask("We talk about tomorrow. What do we say?", "InshaAllah.", "It is a sock.", "I am full.", pic="Sunrise", then="InshaAllah."),
        speak("InshaAllah, I will see you tomorrow.", "Waving hand"), speak("MashaAllah, your picture is beautiful!", "Artist palette"),
        build("Your picture is beautiful.", "Artist palette")]),
    ("Kind to Animals", [
        page("A little cat is thirsty.", "scene:grass|Cat@50,60,52"),
        page("Omar gives the cat some water.", "scene:grass|Boy@28,56,44|Cat@72,62,40|Droplet@50,72,22"),
        page("The cat drinks and drinks. She is happy.", "scene:grass|Cat@50,58,52|Red heart@74,26,22"),
        page("Allah loves people who are kind.", "Red heart"),
        ask("What does the cat want?", "water", "a book", "a hat", pic="Cat", then="A little cat is thirsty."),
        ask("How do we touch a cat?", "softly", "with a shoe", "with a car", pic="Cat", then="We touch a cat softly."),
        speak("I am kind to animals.", "Cat"), speak("The bird needs some water.", "Bird"),
        build("We are kind to animals.", "Rabbit")]),
    ("Ramadan and Eid", [
        page("It is Ramadan. Mom and Dad do not eat in the day.", "scene:grass|Mosque@50,48,66"),
        page("The sun goes down. We eat dates together.", "scene:night|Crescent moon@72,26,32|House@36,68,46"),
        page("After Ramadan, it is Eid!", "scene:night|Crescent moon@50,36,44|Star@24,30,18|Star@78,60,18"),
        page("We wear new clothes and say Eid Mubarak!", "scene:room|Dress@32,54,48|T-shirt@72,54,46"),
        ask("When do we eat dates?", "when the sun goes down", "in the middle of a race", "under the bed", pic="Crescent moon", then="The sun goes down. We eat dates together."),
        ask("What comes after Ramadan?", "Eid", "Monday", "school", pic="Mosque", then="After Ramadan, it is Eid!"),
        ask("What do we say on Eid?", "Eid Mubarak!", "Good night!", "Stop!", pic="Wrapped gift", then="We say Eid Mubarak!"),
        speak("Eid Mubarak, my friend!", "Wrapped gift"), speak("I have new clothes for Eid.", "T-shirt"),
        build("We eat dates together.", "House")]),
]

# The first topic is the main one: the Play button gives a conversation, then
# something else, then the next conversation.
TOPICS = [
    ("talk", "Let's Talk", "scene:none|Girl@28,56,56|Boy@72,56,56", "00A6A6", TALK),
    ("stories", "Stories", "Open book", "8338EC", [(t, [page(t, p)] + s + [speak(x["text"], x["picture"]) for x in (s[0], s[4])]) for t, p, s in STORIES]),
    ("manners", "Islamic Manners", "Mosque", "2A9D8F", MANNERS),
    ("follow", "Listen and Do", "Ear", "E76F51", [(None, s) for s in FOLLOW]),
    ("doing", "Actions", "Man running", "F3722C", [(None, s) for s in DOING]),
    ("opposites", "Opposites", "scene:none|Elephant@38,42,74|Mouse@80,80,34", "3A86FF", [(None, s) for s in OPPOSITES]),
    ("yesno", "Yes or No?", "scene:none|Thumbs up@30,40,56|Thumbs down@72,62,56", "43AA8B", [(None, s) for s in YES_NO]),
    ("where", "Where Is It?", "scene:none|Cat@50,28,48|Package@50,68,60", "FFB703", [(None, s) for s in WHERE]),
    ("riddles", "Riddles", "Thinking face", "F15BB5", [(None, s) for s in RIDDLES]),
    ("many", "One or Many", "scene:none|Duck@50,26,46|Duck@26,70,46|Duck@74,70,46", "4D9DE0", [(None, s) for s in MANY]),
    ("spell", "Spell It", "letter:Abc", "FF6B6B", [(None, s) for s in SPELL]),
]
