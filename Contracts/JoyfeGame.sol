// SPDX-License-Identifier: MIT
// Compatible with OpenZeppelin Contracts ^5.7.0
pragma solidity ^0.8.27;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

/// @notice Funciones de JoyfeWhitelist que puede usar JoyfeGame.
interface IJoyfeWhitelist {
    function allowAddress(address account) external;
    function banAddress(address account) external;
    function isAllowed(address account) external view returns (bool);
    function isBanned(address account) external view returns (bool);
}

/// @notice Funciones de JoyfeToken que puede usar JoyfeGame.
interface IJoyfeToken {
    function mint(address to, uint256 amount) external;
    function transferFrom(address from, address to, uint256 amount) external returns (bool);
}

/// @title JoyfeGame 
/// @notice Controla la lógica del juego, registrar jugador, crear items, consultar jugadores, hacer transacciones.
contract JoyfeGame is Ownable {

    /// @notice Estructura con las propiedades de un jugador.
    struct Player {
        string nick;
        uint256 registeredAt;
        uint256 itemsCount;
        bool registered;
    }

    /// @notice Estructura con las propiedades de un item.
    struct Item {
        uint256 id;
        string name;
        uint256 price;
        uint256 stock;
        bool active;
    }

    /// @notice Es el tipo de cambio fijo, 1 ETH = 1.000.000 JOY.
    /// @dev constant indica que el valor que se la ha asignado al escribir ese trozo de código es su único valor y no puede cambiarse.
    uint256 public constant RATE = 1_000_000;

    /// @notice Dirección del contrato del token JOY, el cuál JoyfeGame puede usar para mintear y cobrar.
    /// @dev immutable hace que solo se le pueda asignar el valor en el constructor o directamente en la declaración, una vez asignado no puede cambiarse.
    IJoyfeToken public immutable joyfeToken;

    /// @notice Dirección del contrato que permite a JoyfeGame permitir y banear jugadores.
    /// @dev immutable hace que solo se le pueda asignar el valor en el constructor o directamente en la declaración, una vez asignado no puede cambiarse.
    IJoyfeWhitelist public immutable joyfeWhitelist;

    /// @notice Saldo en Wei a partir del cual el ETH se envía automáticamente al Owner.
    /// @dev immutable hace que solo se le pueda asignar el valor en el constructor o directamente en la declaración, una vez asignado no puede cambiarse.
    uint256 public immutable threshold;

    /// @dev permite enlazar una dirección con un struct Player.
    mapping(address => Player) private _players;

    /// @dev permite enlazar una dirección con un array de ids de items.
    mapping(address => uint256[]) private _inventory;

    /// @dev catálogo de items, la posición es el id.
    Item[] private _items;

    /// @notice Se emite al registrar un jugador.
    /// @param player dirección del jugador registrado.
    /// @param nick nombre de usuario del jugador.
    /// @dev indexed permite filtrar por el valor que pongas en la dirección en todos los eventos PlayerRegistered.
    event PlayerRegistered(address indexed player, string nick);

    /// @notice Se emite cuando el jugador intercambia ETH por JOY.
    /// @param player dirección que recibe los JOY creados.
    /// @param ethAmount cantidad de ETH que envía.
    /// @param joyAmount la cantidad de JOY equivalentes.
    event TokensSwapped(address indexed player, uint256 ethAmount, uint256 joyAmount);

    /// @notice Se emite cuando se crea un item.
    /// @param id el id del item.
    /// @param name nombre del item.
    /// @param price precio en JOY.
    /// @param stock que cantidades hay del item.
    event ItemCreated(uint256 indexed id, string name, uint256 price, uint256 stock);

    /// @notice Se emite cuando cambia el estado de un item.
    /// @param id id del item.
    /// @param active estado del item, true o false.
    event ItemActiveChanged(uint256 indexed id, bool active);

    /// @notice Se emite al realizar la compra de un item.
    /// @param player dirección del jugador que compra el item.
    /// @param id id del item que se ha comprado.
    /// @param price precio del item.
    event ItemBought(address indexed player, uint256 indexed id, uint256 price);

    /// @notice Se emite cuando se llega al límite de ETH para una retirada automática.
    /// @param to dirección a la que se envía los ETH (el Owner del contrato).
    /// @param amount cantidad de ETH que se envía.
    event FundsWithdrawn(address indexed to, uint256 amount);

    /// @notice Se emite cuando un jugador regala a otro un item.
    /// @param from dirección de quien lo regala.
    /// @param to dirección de quien recibe el item.
    /// @param itemId id del item.
    /// @param price precio del item.
    event ItemGifted(address indexed from, address indexed to, uint256 itemId, uint256 price);

    /// @notice Se lanza cuando la dirección no está permitida o está baneada.
    /// @param caller es la dirección que no está permitida.
    error NotAllowed(address caller);

    /// @notice Se lanza cuando el jugador ya está registrado.
    /// @param caller es la dirección ya registrada.
    error AlreadyRegistered(address caller);

    /// @notice Se lanza cuando el jugador no está registrado.
    /// @param caller es la dirección que no está registrada.
    error NotRegistered(address caller);

    /// @notice Se lanza cuando el nick está vacío.
    error BlankPlayerNick();

    /// @notice Se lanza cuando el nombre del item está vacío.
    error BlankItemName();

    /// @notice Se lanza cuando la cantidad de ETH enviados por el jugador o el precio JOY de un item es inválido.
    error InvalidAmount();

    /// @notice Se lanza cuando el id no es válido.
    /// @param id id inválido.
    error InvalidId(uint256 id);

    /// @notice Se lanza cuando el item no está activo.
    /// @param id id del item.
    error InactiveItem(uint256 id);
    
    /// @notice Se lanza cuando no hay stock del item.
    /// @param id id del item.
    error ItemOutOfStock(uint256 id);
    
    /// @notice Se lanza cuando no se ha podido completar la transferencia.
    /// @param from dirección de quien envía los tokens JOY.
    /// @param to dirección del que recibe los JOY.
    /// @param amount cantidad de JOY. 
    error CantTransfer(address from, address to, uint256 amount);

    /// @notice Se lanza cuando falla la retirada automática.
    /// @param to dirección a la que se envía.
    /// @param amount cantidad que se envía.
    error WithdrawFailed(address to, uint256 amount);

    /// @notice Se lanza cuando te auto regalas un item.
    /// @param from dirección que envía el item
    /// @param receiver dirección que recibe el item.
    error SelfGit(address from, address receiver);

    /// @notice Comprueba que el jugador que se va a registrar es nuevo, está permitido y aún no registrado.
    modifier onlyNewPlayer() {
        if (!joyfeWhitelist.isAllowed(msg.sender)) revert NotAllowed(msg.sender);
        if (_players[msg.sender].registered) revert AlreadyRegistered(msg.sender);
        _;
    }

    /// @notice Comprueba que el jugador esté registrado y no baneado.
    modifier onlyActivePlayer() {
        if (!_players[msg.sender].registered) revert NotRegistered(msg.sender);
        if (joyfeWhitelist.isBanned(msg.sender)) revert NotAllowed(msg.sender);
        _;
    }

    /// @notice Comprueba que el item está disponible, no sea un id inválido, esté activo y tenga stock.
    /// @param id id del item.
    modifier itemAvailable(uint256 id) {
        if (id >= _items.length) revert InvalidId(id);
        if (!_items[id].active) revert InactiveItem(id);
        if (_items[id].stock == 0) revert ItemOutOfStock(id);
        _;
    }

    /// @notice Comprueba que el jugador al que se va a regalar un item, esté registrado y no baneado.
    modifier onlyActiveReceiver(address receiverPlayer) {//
        if (!_players[receiverPlayer].registered) revert NotRegistered(receiverPlayer);
        if (joyfeWhitelist.isBanned(receiverPlayer)) revert NotAllowed(receiverPlayer);
        _;
    }

    /// @param tokenAddress la dirección del contrato JoyfeToken donde están las funciones que se necesitan usar en este contrato (JoyfeGame).
    /// @param whitelistAddress la dirección del contrato JoyfeWhitelist donde están las funciones que se necesitan usar en este contrato(JoyfeGame).
    /// @param thresholdWei se hace una retirada automática al llegar a esta cantidad en wei en el contrato.
    constructor(address tokenAddress, address whitelistAddress, uint256 thresholdWei)
        Ownable(msg.sender)
    {
        joyfeToken = IJoyfeToken(tokenAddress);
        joyfeWhitelist = IJoyfeWhitelist(whitelistAddress);
        threshold = thresholdWei;
    }

    /// @notice Permite al Owner permitir un jugador.
    /// @param account dirección que quieres permitir.
    function allowPlayer(address account) external onlyOwner {
        joyfeWhitelist.allowAddress(account);
    }

    /// @notice Permite al Owner banear un jugador.
    /// @param account dirección que quieres banear.
    function banPlayer(address account) external onlyOwner {
        joyfeWhitelist.banAddress(account);
    }

    /// @notice Registra la dirección que lo llama como jugador. Esta debe estar permitida, no registrada y su nick no puede estar vacío.
    /// @param nick nombre de usuario del jugador.
    function register(string calldata nick) external onlyNewPlayer {
        if (bytes(nick).length == 0) revert BlankPlayerNick();

        _players[msg.sender] = Player({
            nick: nick,
            registeredAt: block.timestamp,
            itemsCount: 0,
            registered: true
        });

        emit PlayerRegistered(msg.sender, nick);
    }

    /// @notice Intercambia ETH por JOY y dispara la retirada automática del balance del contrato.
    function swap() external payable onlyActivePlayer {
        if (msg.value == 0) revert InvalidAmount();
        uint256 amount = msg.value * RATE;
        joyfeToken.mint(msg.sender, amount);
        emit TokensSwapped(msg.sender, msg.value, amount);
        _withdrawIfThreshold();
    }

    /// @notice Crea un item con el nombre, precio y stock que se le pasa.
    /// @param name nombre del item.
    /// @param joyPrice precio en JOY del item.
    /// @param stock que cantidad va a haber de ese item.
    function createItem(string calldata name, uint256 joyPrice, uint256 stock) external onlyOwner {
        if (bytes(name).length == 0) revert BlankItemName();
        if (joyPrice == 0) revert InvalidAmount();

        _items.push(Item({
            id: _items.length,
            name: name,
            price: joyPrice,
            stock: stock,
            active: true
        }));

        emit ItemCreated(_items.length - 1, name, joyPrice, stock);
    }

    /// @notice Cambia el estado de un item, true o false.
    /// @param id id del item que se quiere cambiar.
    /// @param active estado del item, true o false (activo o inactivo).
    function setItemActive(uint256 id, bool active) external onlyOwner {
        if (id >= _items.length) revert InvalidId(id);

        _items[id].active = active;
        emit ItemActiveChanged(id, active);
    }

    /// @notice Comprar un item.
    /// @param id id del item que se va a comprar.
    function buyItem(uint256 id) external onlyActivePlayer itemAvailable(id) {
        Item storage item = _items[id];
        if (!joyfeToken.transferFrom(msg.sender, address(this), item.price)) revert CantTransfer(msg.sender, address(this), item.price);
        item.stock -= 1;
        _inventory[msg.sender].push(id);
        _players[msg.sender].itemsCount += 1;
        emit ItemBought(msg.sender, id, item.price);
    }

    /// @notice Ver la información de un jugador.
    /// @param player dirección del jugador.
    /// @return retorna el struct de un jugador, si no está registrado, devuelve un struct vacío.
    function getPlayer(address player) external view returns (Player memory) {
        return _players[player];
    }

    /// @notice Ver el inventario de un jugador.
    /// @param player dirección del jugador.
    /// @return retorna un array con los ids de los items que tiene el jugador.
    function getPlayerInventory(address player) external view returns (uint256[] memory) {
        return _inventory[player];
    }

    /// @dev Comprueba que el balance del contrato haya llegado al límite para hacer una retirada automática.
    function _withdrawIfThreshold() private {
        uint256 balance = address(this).balance;
        if (balance < threshold) return;

        (bool ok, ) = payable(owner()).call{value: balance}("");
        if (!ok) revert WithdrawFailed(owner(), balance);
        emit FundsWithdrawn(owner(), balance);
    }

    /// @notice Regalar un item a otro jugador.
    /// @param to dirección de quien recibe el item.
    /// @param id id del item.
    function giftItem(address to, uint256 id) external onlyActivePlayer itemAvailable(id) onlyActiveReceiver(to) {
        if (to == msg.sender) revert SelfGift(msg.sender, to);
        Item storage item = _items[id];
        if (!joyfeToken.transferFrom(msg.sender, address(this), item.price)) revert CantTransfer(msg.sender, address(this), item.price);
        item.stock -= 1;
        _inventory[to].push(id);
        _players[to].itemsCount += 1;
        emit ItemGifted(msg.sender, to, id, item.price);
    
    }
}
