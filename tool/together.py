"""Talks for two: two children (or a child and a grown-up) take a part each.

Every talk is (title, picture, first part, second part, lines). The lines take
turns, starting with the first part. The app plays each talk twice, with the
parts changed, so both children say every line. Keep lines short: at most seven
words or so, and no line that needs a prop.
"""

TOGETHER = [
    ("Hello, Friend", "scene:grass|Girl@30,60,46|Boy@70,60,46", "Friend", "New friend", [
        "Hello, my friend! What is your name?", "My name is Pip, and what is your name?",
        "I am Zara. How are you?", "I am fine, thank you.",
        "Do you want to play?", "Yes! What can we play?",
        "Let's play with my ball.", "Great! Let's go!"]),
    ("The Fruit Shop", "scene:room|Red apple@28,40,34|Banana@70,40,36|Mango@50,72,36", "Shopkeeper", "Customer", [
        "Welcome to my shop!", "Hello! Do you have bananas?",
        "Yes. How many do you want?", "I want five, please.",
        "Here you are.", "How much is it?",
        "It is ten rupees.", "Here is the money. Thank you!"]),
    ("Doctor, Doctor", "scene:room|Face with thermometer@36,54,48|Teddy bear@72,64,40", "Doctor", "Sick child", [
        "Hello. What is the matter?", "My head hurts, doctor.",
        "Do you feel hot?", "Yes, and I am very tired.",
        "Open your mouth, please.", "Is it bad, doctor?",
        "No. Drink water and rest.", "Thank you. I feel better!"]),
    ("Eating Out", "scene:room|Man cook@30,50,52|Cooked rice@74,66,40", "Cook", "Customer", [
        "What do you want to eat?", "Rice and chicken, please.",
        "Do you want some juice?", "Yes, orange juice, please.",
        "Here is your food.", "It smells so good!",
        "Do you like it?", "It is very yummy!"]),
    ("On the Phone", "Mobile phone", "Caller", "Friend", [
        "Hello! Can you hear me?", "Yes, I can hear you.",
        "What are you doing?", "I am drawing a picture.",
        "Can you come to my house?", "I have to ask my mom.",
        "Okay, I will wait.", "She said yes! I am coming!"]),
    ("Our School", "scene:room|Woman teacher@36,50,60|Books@78,72,36", "Teacher", "Student", [
        "Good morning! Please sit down.", "Good morning, teacher.",
        "What day is it today?", "Today is Monday.",
        "Can you read this word?", "I need some help, please.",
        "Let's read it together.", "Now I can read it!"]),
    ("On the Bus", "scene:grass|Bus@50,56,66", "Bus driver", "Passenger", [
        "Come in! Where are you going?", "I am going to the park.",
        "Please sit down.", "Is the park far from here?",
        "No, it is very near.", "I can see the trees!",
        "This is your stop.", "Thank you! Have a nice day!"]),
    ("Where Is My Teddy?", "Teddy bear", "Child", "Helper", [
        "I can not find my teddy.", "Where did you play with it?",
        "I played in my room.", "Did you look under the bed?",
        "It is not under the bed.", "Look! What is behind the door?",
        "It is my teddy!", "I am so happy for you!"]),
    ("I Am Sorry", "scene:room|Boy@30,56,48|Crayon@72,66,40", "Artist", "Friend", [
        "Who broke my crayon?", "I did. I am very sorry.",
        "It is okay. Did you fall?", "Yes, I fell on it.",
        "Are you hurt?", "No, I am okay now.",
        "Do you want to draw with me?", "Yes! You are a good friend."]),
    ("Guests Are Here", "scene:grass|House with garden@50,42,60", "Guest", "Host", [
        "Assalamu alaikum!", "Wa alaikum assalam! Please come in.",
        "Your home is very nice.", "Thank you. Please sit here.",
        "Can I have some water?", "Yes. Do you want dates too?",
        "Yes, please. You are so kind.", "Please come again soon!"]),
]
