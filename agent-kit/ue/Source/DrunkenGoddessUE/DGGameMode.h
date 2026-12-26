#pragma once

#include "CoreMinimal.h"
#include "GameFramework/GameModeBase.h"
#include "DGGameMode.generated.h"

UCLASS()
class DRUNKENGODDESSUE_API ADGGameMode : public AGameModeBase
{
	GENERATED_BODY()

public:
	ADGGameMode();

	virtual void StartPlay() override;
};
