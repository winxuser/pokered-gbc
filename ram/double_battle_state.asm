; The debug double-battle arena does not use the other arms of this union.
; Move this state to dedicated banked WRAM before enabling story battles.
wDoubleBattleState::
wDoubleBattlers:: ds DOUBLE_MON_SIZE * DOUBLE_BATTLER_COUNT
wDoubleActor:: db
wDoubleScan:: db
wDoubleBest:: db
wDoubleBestPriority:: db
wDoubleBestSpeed:: dw
wDoubleCandidatePriority:: db
wDoubleChoice:: db
wDoubleTarget:: db
wDoubleMove:: db
wDoubleDamage:: db
wDoubleHitCount:: db
wDoubleRenderSlot:: db
wDoubleFrameCounter:: db
wDoubleResult:: db
wDoubleBattleStateEnd::
ASSERT wDoubleBattleStateEnd - wDoubleBattleState <= 180

