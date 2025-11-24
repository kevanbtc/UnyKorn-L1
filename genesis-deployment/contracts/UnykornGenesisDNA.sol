// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/*
    ================================================================
                        UNYKORN GENESIS DNA
    ================================================================
    Four-chromosome sovereign genome.
    Immutable species identity of the Unykorn L1 chain.
*/

contract UnykornGenesisDNA {
    string public constant NAME = "Unykorn Genesis DNA";
    string public constant VERSION = "1.0.0";

    address public immutable deployer;
    uint256 public immutable timestamp;

    bytes32 public immutable GENOME_HASH;
    bytes32 public immutable CHR_A;
    bytes32 public immutable CHR_B;
    bytes32 public immutable CHR_C;
    bytes32 public immutable CHR_D;

    event GenomeBorn(
        bytes32 indexed hash,
        bytes32 chrA,
        bytes32 chrB,
        bytes32 chrC,
        bytes32 chrD,
        address creator,
        uint256 timestamp
    );

    constructor(
        bytes32 _A,
        bytes32 _B,
        bytes32 _C,
        bytes32 _D
    ) {
        deployer = msg.sender;
        timestamp = block.timestamp;

        CHR_A = _A;
        CHR_B = _B;
        CHR_C = _C;
        CHR_D = _D;

        GENOME_HASH = sha256(
            abi.encodePacked(_A, _B, _C, _D, msg.sender, block.timestamp)
        );

        emit GenomeBorn(GENOME_HASH, _A, _B, _C, _D, msg.sender, block.timestamp);
    }
}
