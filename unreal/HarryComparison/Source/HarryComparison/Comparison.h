#pragma once

#include "CoreMinimal.h"
#include "GameFramework/GameModeBase.h"
#include "GameFramework/HUD.h"
#include "ProceduralMeshComponent.h"
#include "Math/Float16Color.h"
#include "Comparison.generated.h"

class ACameraActor;
class ADirectionalLight;

struct FHarryClip
{
    FString Label;
    int32 Start = 0, Count = 0;
    float Duration = 0;
};

struct FHarrySurface
{
    TArray<int32> Points, Indices;
    TArray<FVector2D> UV;
    TArray<FColor> Colors;
    TArray<FVector> Position, Normal;
    TArray<FProcMeshTangent> Tangent;
};

struct FHarryTrack
{
    TArray<FHarryClip> Clips;
    TArray<FFloat16Color> Samples;
    TArray<FVector> Position, Normal;
    FHarrySurface Surfaces[4];
    int32 Points = 0, Frames = 0;
    bool Load(UProceduralMeshComponent* Mesh, bool Edited);
    void Pose(UProceduralMeshComponent* Mesh, int32 Clip, double Time, bool Create = false);
};

UCLASS()
class AComparisonGameMode : public AGameModeBase
{
    GENERATED_BODY()
public:
    AComparisonGameMode();
};

UCLASS()
class AComparisonHUD : public AHUD
{
    GENERATED_BODY()
public:
    virtual void BeginPlay() override;
    virtual void Tick(float DeltaSeconds) override;
    virtual void DrawHUD() override;
private:
    UPROPERTY()
    TObjectPtr<ACameraActor> Lens;
    UPROPERTY()
    TArray<TObjectPtr<UProceduralMeshComponent>> Meshes;
    UPROPERTY()
    TArray<TObjectPtr<ADirectionalLight>> Lights;

    FHarryTrack Tracks[2];
    int32 Selection = 2, ClipIndex = 0;
    double Elapsed = 0, Yaw = -16.04, Height = 90, Span = 248;
    bool Playing = true, Studio = true, Ready = false, ShowLabels = true;

    void Frame(double Center, double Size, double Degrees);
    void Lighting();
    void Arrange();
};
