#pragma once

#include "CoreMinimal.h"
#include "Engine/GameInstance.h"
#include "DGGameInstance.generated.h"

UCLASS()
class DRUNKENGODDESSUE_API UDGGameInstance : public UGameInstance
{
	GENERATED_BODY()

public:
	virtual void Init() override;

	void StartGame();
};
