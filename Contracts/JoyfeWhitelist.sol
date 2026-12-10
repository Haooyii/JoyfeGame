// SPDX-License-Identifier: MIT
// Compatible with OpenZeppelin Contracts ^5.7.0
pragma solidity ^0.8.27;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

/// @title JoyfeWhitelist.
/// @notice Controla el estado de una dirección.
contract JoyfeWhitelist is Ownable {

    /// @notice dice los estados en los que puede estar una dirección
    enum Status { Unregistered, Allowed, Banned }

    /// @dev enlaza una dirección con un estado
    mapping (address => Status) private _addressStatus;

    /// @notice donde se guarda la dirección autorizada
    address public joyfeGame;

    /// @notice Se emite cuando el Owner cambia la dirección autorizada.
    /// @param before es la dirección autorizada antigua.
    /// @param newGame es la dirección autorizada nueva.
    event JoyfeGameChanged(address indexed before, address indexed newGame);

    /// @notice Se emite cuando cambia el estado de una dirección.
    /// @param account la dirección del que se ha cambiado el estado.
    /// @param before el estado antes del cambio.
    /// @param newStatus el nuevo estado.
    event StatusChanged(address indexed account, Status before, Status newStatus);

    /// @notice Se lanza cuando la dirección no es el Owner ni una autorizada.
    /// @param caller muestra la dirección no autorizada que quiere ejecutar la función.
    error NotOwnerOrGame(address caller);

    /// @notice Se lanza si se intenta autorizar o cambiar el estado de la dirección 0.
    error InvalidAddress();

    /// @notice Se lanza si al intentar permitir una dirección, esta está baneada.
    /// @param account la dirección del que está baneado.
    /// @param current el estado actual de la dirección.
    error BannedAddress(address account, Status current);

    /// @notice Se lanza si al querer desbanear una dirección, esta no está baneada.
    /// @param account la dirección del que no está baneado.
    /// @param current el estado actual de la dirección.
    error NotBanned(address account, Status current);

    /// @notice Comprueba que la función en donde está el modificador, solo la puede ejecutar el Owner o una dirección autorizada.
    modifier onlyOwnerOrGame() {
        if (msg.sender != owner() && msg.sender != joyfeGame) revert NotOwnerOrGame(msg.sender);
        _;
    }

    constructor(address initialOwner)
        Ownable(initialOwner)
    {}

    /// @notice Permite al Owner cambiar la dirección autorizada que puede permitir, desbanear o banear direcciones.
    /// @param newGame es la dirección autorizada.
    function setJoyfeGame(address newGame) external onlyOwner {
        if (newGame == address(0)) revert InvalidAddress();
        address before = joyfeGame;
        joyfeGame = newGame;
        emit JoyfeGameChanged(before, newGame);
    }

    /// @notice Cambia el estado de una dirección a Allowed.
    /// @param account la dirección del que se quiere cambiar el estado.
    function allowAddress(address account) external onlyOwnerOrGame {
        if (account == address(0)) revert InvalidAddress();
        if (_addressStatus[account] == Status.Banned) revert BannedAddress(account, _addressStatus[account]);
        Status before = _addressStatus[account];
        _addressStatus[account] = Status.Allowed;
        emit StatusChanged(account, before, _addressStatus[account]);
    }

    /// @notice Banea una dirección.
    /// @param account la dirección del que se quiere cambiar el estado.
    function banAddress(address account) external onlyOwnerOrGame {
        if (account == address(0)) revert InvalidAddress();
        Status before = _addressStatus[account];
        _addressStatus[account] = Status.Banned;
        emit StatusChanged(account, before, _addressStatus[account]);
    }

    /// @notice Desbanea una dirección.
    /// @param account la dirección del que se quiere cambiar el estado.
    function unbanAddress(address account) external onlyOwner {
        if (account == address(0)) revert InvalidAddress();
        if (_addressStatus[account] != Status.Banned) revert NotBanned(account, _addressStatus[account]);
        Status before = _addressStatus[account];
        _addressStatus[account] = Status.Unregistered;
        emit StatusChanged(account, before, _addressStatus[account]);
    }

    /// @notice Muestra si una dirección es permitida.
    /// @param account la dirección del que se quiere comprobar el estado.
    /// @return devuelve true si la dirección es Allowed.
    function isAllowed(address account) external view returns (bool) {
        return _addressStatus[account] == Status.Allowed;
    }

    /// @notice Muestra si una dirección está baneada.
    /// @param account la dirección del que se quiere comprobar el estado.
    /// @return devuelve true si la dirección es Banned.
    function isBanned(address account) external view returns (bool) {
        return _addressStatus[account] == Status.Banned;
    }
}