; The debug double-battle arena does not use the other arms of this union.
; Move this state to dedicated banked WRAM before enabling story battles.
wDoubleBattleState::
wDoubleBattlers:: ds DOUBLE_MON_SIZE * DOUBLE_BATTLER_COUNT
wDoubleReserveBuffer:: ds DOUBLE_MON_SIZE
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
wDoubleMoveData:: ds 6
wDoubleInitSlot:: db
wDoubleInitMove:: db
wDoubleAttackStat:: db
wDoubleDefenseStat:: db
wDoublePower:: db
wDoubleMoveType:: db
wDoubleMenuSlot:: db
wDoubleTypeEntry:: ds 3
wDoubleDefendingType:: db
wDoubleSecondType:: db
wDoubleMissCount:: db
wDoubleRound:: db
wDoubleReplaced:: db
wDoubleReserveSlot:: db
wDoubleBenchChoice:: db
wDoubleBenchRow:: db
wDoubleForced:: db
wDoubleInteractive:: db
wDoublePartyView:: db
wDoublePartyRosterSlot:: db
wDoubleGaugeOld:: ds DOUBLE_BATTLER_COUNT
wDoubleGaugeNew:: ds DOUBLE_BATTLER_COUNT
wDoubleGaugeAnimating:: db
wDoubleGaugeSlot:: db
wDoubleGaugeChanged:: db
wDoubleBattleStateEnd::
ASSERT wDoubleBattleStateEnd - wDoubleBattleState <= 180

