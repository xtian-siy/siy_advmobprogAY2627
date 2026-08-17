# Siy, Christian Gabriel S. CCIT
## INF233
## CTADMOBL Advanced Mobile Programming 
## A new Flutter project.

A Flutter project that focuses on advance topics. Covering the web to mobile transactions

## Lab Activity Instance 0

## Laboratory list

- **Lab 1 - Theme (Dark/Light Mode)**: In this lab, I try to explore basic state management by building a light and dark mode toggle using `Provider` and `ChangeNotifier`. The app starts in default which is the light mode, then updates the whole UI theme when the switch is toggled. I also added a second screen with a simple counter to show ephemeral state (`setState`) that will compare it with app-wide state (theme). Also the difference between `Provider` and `setState` that for provider it manages global states, while setState manages local state. <3


- **lab 2 - Search bar, Detail screen, Settings w/ Dark mode functionality **: In this activity, I think I reused past functionalities from last mobile programming course like the inkwell and etc.. And also it utilizes the MVCS (model-view-controller-service) tht separates the model, screens, and service. The service (fether) starts with the ProductService that will be a bridge to the .env (external) fpr the dummy_json. And the model which I think translates the Json file into a more readable and structured way instead of just a raw file, and lastly the screens, which translate it into more visual way to present the products. <3

- **Lab 3 - Cart screen, Bottom Navigation, FloatingActionButton, and Cart Functionality: In this activity, I enhanced the previous laboratory by adding a new cart screen that utilizes the DummyJSON Cart API. The cart gets the products based on the user ID and displays the products together with their quantity, price, discount, subtotal, and total price. I also made the cart products clickable so that when I click a product, it will redirect to the product detail screen. I also changed the navigation of the application by putting the Chat functionality into a FloatingActionButton instead of having it as one of the bottom navigation items, and is hidden whenever I am inside the Cart screen as required by the activity. I used the DummyJSON Carts API to retrieve a specific user's cart and also implemented the add-to-cart endpoint by passing the product ID and quantity. Since DummyJSON is mainly used for testing and demonstration, the cart changes from the API are simulated, so I handled the quantity changes and price computations locally in Flutter. This activity helped me understand how to connect an API with a cart system, manage changing values using setState, and combine API data with interactive mobile UI components.