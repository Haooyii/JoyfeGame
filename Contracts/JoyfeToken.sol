// SPDX-License-Identifier: MIT
// Compatible with OpenZeppelin Contracts ^5.7.0
pragma solidity ^0.8.27;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";

/// @title JoyfeToken
/// @notice ERC20 token (JOY) usado como moneda del juego JoyfeGame. Solo la dirección autorizada puede mintear. 
contract JoyfeToken is ERC20, Ownable {

    ///@notice donde se guarda la dirección que puede mintear.
    address public joyfeGame;

    /// @notice Se emite cuando el Owner cambia la dirección autorizada para mintear.
    /// @param before es la dirección antigua que podía mintear.
    /// @param newGame es la dirección nueva que puede mintear .
    event JoyfeGameChanged(address indexed before, address indexed newGame);

    ///@notice Se lanza cuando la dirección que quiere mintear no coincide con la dirección autorizada.
    ///@param caller para que salga la dirección de la dirección no autorizada que quiere mintear.
    error NotJoyfeGame(address caller);

    ///@notice Se lanza si se intenta autorizar la dirección 0.
    error InvalidAddress();

    ///@notice Comprobación de que la dirección que quiera mintear sea la dirección autorizada.
    modifier isJoyfeGame() {
        if (msg.sender != joyfeGame) revert NotJoyfeGame(msg.sender);
        _;
    }

    constructor(address initialOwner)
        ERC20("JoyfeToken", "JOY")
        Ownable(initialOwner)
    {}

    ///@notice Permite al Owner cambiar la dirección autorizada para mintear.
    ///@param newGame es la dirección autorizada.
    function setJoyfeGame(address newGame) external onlyOwner {
        if (newGame == address(0)) revert InvalidAddress();
        address before = joyfeGame;
        joyfeGame = newGame;
        emit JoyfeGameChanged(before, newGame);
    }

    ///@notice Permite mintear a la dirección autorizada.
    ///@param to dirección que recibe los tokens JOY creados.
    ///@param amount es la cantidad de tokens JOY que va a recibir.
    function mint(address to, uint256 amount) external isJoyfeGame {
        _mint(to, amount);
    }
}
