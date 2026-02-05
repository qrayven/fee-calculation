module tokens::basic_token;

use iota::coin;

/// One-Time-Witness of kind: `Coin<package_object::basic_token::BASIC_TOKEN>`
public struct BASIC_TOKEN has drop {}

fun init(witness: BASIC_TOKEN, ctx: &mut TxContext) {
    let (treasurycap, metadata) = coin::create_currency(
        witness,
        6,                  // decimals
        b"BaseToken",
        b"Base Token",
        b"Description of the token",
        option::none(),     // icon URL
        ctx
    );

    // transfer the `TreasuryCap` to the sender, admin capabilities
    transfer::public_transfer(treasurycap, tx_context::sender(ctx));

    // metadata is typically frozen after creation
    transfer::public_freeze_object(metadata);
}




