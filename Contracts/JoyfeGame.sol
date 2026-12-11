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

    /// @notice Si eres el Owner, permitir una dirección (Player).
    /// @param account dirección que quieres permitir.
    function allowPlayer(address account) external onlyOwner {
        joyfeWhitelist.allowAddress(account);
    }

    /// @notice Si eres el Owner, banear una dirección (Player).
    /// @param account dirección que quieres baner.
    function banPlayer(address account) external onlyOwner {
        joyfeWhitelist.banAddress(account);
    }
}
