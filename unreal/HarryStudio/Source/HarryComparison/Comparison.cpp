#include "Comparison.h"
#include "Camera/CameraActor.h"
#include "Camera/CameraComponent.h"
#include "Components/DirectionalLightComponent.h"
#include "Engine/Canvas.h"
#include "Engine/DirectionalLight.h"
#include "Engine/Engine.h"
#include "Engine/Texture2D.h"
#include "Engine/World.h"
#include "GameFramework/PlayerController.h"
#include "HAL/FileManager.h"
#include "Serialization/Archive.h"
#include "Misc/Parse.h"
#include "ImageUtils.h"
#include "InputCoreTypes.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "Misc/CommandLine.h"
#include "Misc/Paths.h"
#include "Modules/ModuleManager.h"

IMPLEMENT_PRIMARY_GAME_MODULE(FDefaultGameModuleImpl, HarryComparison, "HarryComparison");

AComparisonGameMode::AComparisonGameMode()
{
    HUDClass = AComparisonHUD::StaticClass();
    DefaultPawnClass = nullptr;
}

bool FHarryTrack::Load(UProceduralMeshComponent* Mesh, bool Edited)
{
    const FString Filename = FPaths::Combine(FPaths::ProjectContentDir(), TEXT("Playback"),
        Edited ? TEXT("HarryEdit.bin") : TEXT("Harry.bin"));
    TUniquePtr<FArchive> Stream(IFileManager::Get().CreateFileReader(*Filename));
    if (!Stream) return false;
    FArchive& In = *Stream;
    uint32 Magic = 0;
    int32 ClipCount = 0;
    In << Magic << Points << Frames << ClipCount;
    if (In.IsError() || Magic != 0x31435048 || Points != (Edited ? 18449 : 494)
        || Frames != 366 || ClipCount != 11) return false;
    for (int32 I = 0; I < ClipCount; ++I)
    {
        ANSICHAR NameBytes[33] = {};
        In.Serialize(NameBytes, 32);
        FHarryClip& Clip = Clips.AddDefaulted_GetRef();
        Clip.Label = ANSI_TO_TCHAR(NameBytes);
        In << Clip.Start << Clip.Count << Clip.Duration;
        if (In.IsError() || Clip.Start < 0 || Clip.Start >= Frames || Clip.Count < 1
            || Clip.Count > Frames - Clip.Start || !(Clip.Duration > 0 && Clip.Duration < 60)) return false;
    }
    static_assert(sizeof(FFloat16Color) == 8);
    Samples.SetNumUninitialized(Points * Frames * 2);
    In.Serialize(Samples.GetData(), int64(Samples.Num()) * 8);
    Position.SetNumUninitialized(Points);
    Normal.SetNumUninitialized(Points);
    int32 Total = 0;
    for (int32 S = 0; S < 4; ++S)
    {
        FHarrySurface& Surface = Surfaces[S];
        int32 ImageLength = 0, Corners = 0;
        In << ImageLength << Corners;
        if (In.IsError() || ImageLength < 8 || ImageLength > 8000000 ||
            Corners < 3 || Corners > 110000 || Corners % 3 != 0) return false;
        TArray<uint8> Image;
        Image.SetNumUninitialized(ImageLength);
        In.Serialize(Image.GetData(), ImageLength);
        if (In.IsError()) return false;
        UTexture2D* Paint = FImageUtils::ImportBufferAsTexture2D(
            TArrayView64<const uint8>(Image.GetData(), Image.Num()));
        const TCHAR* Asset = S == 3 ? TEXT("/Game/Studio/M_Glasses.M_Glasses")
                                    : TEXT("/Game/Studio/M_Portrait.M_Portrait");
        UMaterialInterface* Parent = LoadObject<UMaterialInterface>(nullptr, Asset);
        if (!Paint || !Parent) return false;
        UMaterialInstanceDynamic* Material = UMaterialInstanceDynamic::Create(Parent, Mesh);
        if (!Material) return false;
        Material->SetTextureParameterValue(TEXT("Paint"), Paint);
        Paints[S] = Paint;
        Mesh->SetMaterial(S, Material);
        Total += Corners;
        Surface.Position.SetNumUninitialized(Corners);
        Surface.Normal.SetNumUninitialized(Corners);
        Surface.Tangent.SetNum(Corners);
        for (int32 I = 0; I < Corners; ++I)
        {
            int32 Point = 0;
            float U = 0, V = 0;
            uint8 R = 0, G = 0, B = 0, A = 0;
            In << Point << U << V << R << G << B << A;
            if (In.IsError() || Point < 0 || Point >= Points ||
                !FMath::IsFinite(U) || !FMath::IsFinite(V)) return false;
            Surface.Points.Add(Point);
            Surface.UV.Emplace(U, V);
            Surface.Colors.Emplace(R, G, B, A);
            // Reversing the forward axis flips the winding. Keep each UV on its corner.
            Surface.Indices.Add(I + (I % 3 == 1 ? 1 : I % 3 == 2 ? -1 : 0));
        }
    }
    if (!In.AtEnd() || Total != (Edited ? 36346 : 954) * 3) return false;
    Pose(Mesh, 0, 0, true);
    return true;
}

static FVector ToStudio(const FFloat16Color& Value)
{
    return FVector(-Value.B.GetFloat(), Value.R.GetFloat(), Value.G.GetFloat());
}

void FHarryTrack::Pose(UProceduralMeshComponent* Mesh, int32 ClipIndex, double Time, bool Create)
{
    const FHarryClip& Clip = Clips[ClipIndex];
    const double Phase = FMath::Fmod(Time, double(Clip.Duration)) * Clip.Count / Clip.Duration;
    const int32 Frame = FMath::Min(int32(Phase), Clip.Count - 1);
    const int32 A = (Clip.Start + Frame) * Points;
    const int32 B = (Clip.Start + (Frame + 1) % Clip.Count) * Points;
    const int32 Offset = Points * Frames;
    for (int32 I = 0; I < Points; ++I)
    {
        Position[I] = FMath::Lerp(ToStudio(Samples[A+I]), ToStudio(Samples[B+I]), Phase - Frame) * 100.;
        Normal[I] = FMath::Lerp(ToStudio(Samples[Offset+A+I]), ToStudio(Samples[Offset+B+I]),
                                 Phase - Frame).GetSafeNormal();
    }
    for (int32 S = 0; S < 4; ++S)
    {
        FHarrySurface& Part = Surfaces[S];
        for (int32 I = 0; I < Part.Points.Num(); ++I)
        {
            const int32 Id = Part.Points[I];
            Part.Position[I] = Position[Id];
            const FVector N = Normal[Id];
            Part.Normal[I] = N;
            const FVector Axis = FMath::Abs(N.Z) < .95 ? FVector::UpVector : FVector::RightVector;
            Part.Tangent[I] = FProcMeshTangent(FVector::CrossProduct(Axis, N).GetSafeNormal(), false);
        }
        if (Create)
            Mesh->CreateMeshSection(S, Part.Position, Part.Indices, Part.Normal, Part.UV, Part.Colors, Part.Tangent, false);
        else
            Mesh->UpdateMeshSection(S, Part.Position, Part.Normal, Part.UV, Part.Colors, Part.Tangent);
    }
}

namespace
{
FVector StudioVector(HarryStudio::V Value)
{
    return FVector(Value.x,Value.y,Value.z);
}
}

bool AComparisonHUD::CreatePortrait()
{
    std::array<std::vector<HarryStudio::Corner>,4> Source;
    for (int32 S=0; S<4; ++S)
    {
        const FHarrySurface& Part=Tracks[1].Surfaces[S];
        for (int32 I=0; I<Part.Points.Num(); ++I)
        {
            const FColor Col=Part.Colors[I];
            Source[S].push_back({Part.Points[I],float(Part.UV[I].X),float(Part.UV[I].Y),
                                 Col.R/255.f,Col.G/255.f,Col.B/255.f});
        }
    }
    if (!Portrait.Build(Source) || Portrait.triangles!=146440) return false;
    const TCHAR* Names[] = {TEXT("M_Uniform"),TEXT("M_Knit"),TEXT("M_Skin"),TEXT("M_Locks"),
                            TEXT("M_Hands"),TEXT("M_Rims"),TEXT("M_Lenses")};
    const int32 PaintIndex[]={0,1,2,0,0,3,3};
    for (int32 S=0; S<HarryStudio::Count; ++S)
    {
        const FString Path=FString::Printf(TEXT("/Game/Studio/%s.%s"),Names[S],Names[S]);
        UMaterialInterface* Base=LoadObject<UMaterialInterface>(nullptr,*Path);
        if (!Base) return false;
        UMaterialInstanceDynamic* Instance=UMaterialInstanceDynamic::Create(Base,Meshes[2].Get());
        if (!Instance) return false;
        if (S<HarryStudio::Metal)
            Instance->SetTextureParameterValue(TEXT("Paint"),Tracks[1].Paints[PaintIndex[S]].Get());
        Meshes[2]->SetMaterial(S,Instance);
        const auto& Part=Portrait.sections[S];
        FHarrySurface& Output=StudioSections[S];
        for (const auto& Corner : Part.corners)
        {
            Output.UV.Emplace(Corner.u,Corner.v);
            Output.Colors.Add(FLinearColor(Corner.ao,Corner.rough,Corner.spec,1.f).ToFColor(false));
        }
        for (size_t J=0;J<Part.indices.size();J+=3)
        {
            Output.Indices.Add(Part.indices[J]);
            Output.Indices.Add(Part.indices[J+2]);
            Output.Indices.Add(Part.indices[J+1]);
        }
        Output.Position.SetNumUninitialized(Output.UV.Num());
        Output.Normal.SetNumUninitialized(Output.UV.Num());
        Output.Tangent.SetNum(Output.UV.Num());
    }
    StudioPose.resize(Tracks[1].Points);
    UpdatePortrait(true);
    return true;
}

void AComparisonHUD::UpdatePortrait(bool Create)
{
    for (int32 I=0; I<Tracks[1].Points; ++I)
    {
        const FVector& P=Tracks[1].Position[I];
        StudioPose[I]={float(P.X),float(P.Y),float(P.Z)};
    }
    Portrait.Evaluate(StudioPose);
    for (int32 S=0; S<HarryStudio::Count; ++S)
    {
        const auto& Src=Portrait.sections[S];
        FHarrySurface& Dst=StudioSections[S];
        for (int32 I=0; I<Dst.Position.Num(); ++I)
        {
            const int32 P=Src.corners[I].point;
            Dst.Position[I]=StudioVector(Portrait.positions[P]);
            Dst.Normal[I]=StudioVector(Portrait.normals[P]);
            const auto T=Src.tangent[I];
            bool Flip=Portrait.normals[P].Cross(T).Dot(Src.bitangent[I])<0.f;
            Dst.Tangent[I]=FProcMeshTangent(StudioVector(T),Flip);
        }
        if (Create)
            Meshes[2]->CreateMeshSection(S,Dst.Position,Dst.Indices,Dst.Normal,Dst.UV,Dst.Colors,Dst.Tangent,false);
        else
            Meshes[2]->UpdateMeshSection(S,Dst.Position,Dst.Normal,Dst.UV,Dst.Colors,Dst.Tangent);
    }
}

void AComparisonHUD::BeginPlay()
{
    Super::BeginPlay();
    APlayerController* PC = GetOwningPlayerController();
    PC->bAutoManageActiveCameraTarget = false;
    PC->SetInputMode(FInputModeGameOnly());
    Lens = GetWorld()->SpawnActor<ACameraActor>();
    Lens->GetCameraComponent()->SetProjectionMode(ECameraProjectionMode::Orthographic);
    Lens->GetCameraComponent()->SetConstraintAspectRatio(false);
    PC->SetViewTarget(Lens);

    for (int32 I = 0; I < 3; ++I)
    {
        AActor* Body = GetWorld()->SpawnActor<AActor>();
        UProceduralMeshComponent* Mesh = NewObject<UProceduralMeshComponent>(Body);
        Body->SetRootComponent(Mesh);
        Mesh->SetCollisionEnabled(ECollisionEnabled::NoCollision);
        Mesh->SetMobility(EComponentMobility::Movable);
        Mesh->RegisterComponent();
        Meshes.Add(Mesh);
        if (I < 2 && !Tracks[I].Load(Mesh, I == 1))
        {
            UE_LOG(LogTemp, Fatal, TEXT("Harry playback load failed for model %d. Rebuild with the supplied kit."), I);
            return;
        }
    }
    for (int32 I = 0; I < Tracks[0].Clips.Num(); ++I)
    {
        const FHarryClip& A = Tracks[0].Clips[I];
        const FHarryClip& B = Tracks[1].Clips[I];
        if (A.Label != B.Label || A.Duration != B.Duration || A.Start != B.Start || A.Count != B.Count)
        {
            UE_LOG(LogTemp, Fatal, TEXT("The comparison clips do not match"));
            return;
        }
    }
    if (!CreatePortrait())
    {
        UE_LOG(LogTemp, Fatal, TEXT("UE portrait initialization failed. Check the cooked Studio materials and media."));
        return;
    }
    // Studio backdrop behind the two turntables, kept independent of scene exposure.
    AActor* Wall = GetWorld()->SpawnActor<AActor>();
    UProceduralMeshComponent* Back = NewObject<UProceduralMeshComponent>(Wall);
    Wall->SetRootComponent(Back);
    Back->SetCastShadow(false);
    Back->RegisterComponent();
    TArray<FVector> Quad = {{240,-1600,-900},{240,1600,-900},{240,1600,900},{240,-1600,900}};
    TArray<FVector2D> UV = {{0,1},{1,1},{1,0},{0,0}};
    TArray<FColor> Tint = {{3,5,10},{3,5,10},{14,23,35},{14,23,35}};
    Back->CreateMeshSection(0, Quad, {0,1,2,0,2,3}, {}, UV, Tint, {}, false);
    Back->SetMaterial(0, LoadObject<UMaterialInterface>(nullptr, TEXT("/Game/Studio/M_Wall.M_Wall")));

    for (int32 I = 0; I < 3; ++I)
    {
        ADirectionalLight* Lamp = GetWorld()->SpawnActor<ADirectionalLight>();
        Lamp->GetLightComponent()->SetMobility(EComponentMobility::Movable);
        Lamp->GetLightComponent()->SetCastShadows(I == 0);
        Lights.Add(Lamp);
    }
    Lighting();
    Arrange();
    Ready = true;
    if (FParse::Param(FCommandLine::Get(), TEXT("HarryCheck")))
    {
        for (int32 I = 0; I < Tracks[0].Clips.Num(); ++I)
        {
            for (int32 J = 0; J < 2; ++J)
                Tracks[J].Pose(Meshes[J], I, Tracks[J].Clips[I].Duration * .5);
            UpdatePortrait();
            for (const auto& P : Portrait.positions)
                if (StudioVector(P).ContainsNaN() || StudioVector(P).SizeSquared()>160000.)
                {
                    UE_LOG(LogTemp, Fatal, TEXT("Invalid studio pose in clip %d"),I);
                    return;
                }
        }
        UE_LOG(LogTemp, Display, TEXT("HARRY_UE_PASS 3 variants, 146440 portrait triangles, 11 paired clips"));
        FPlatformMisc::RequestExit(false);
    }
}

void AComparisonHUD::Lighting()
{
    const FRotator Angles[] = {{-34,-39,0}, {-22,48,0}, {-25,-163,0}};
    const FLinearColor Tints[] = {{1.f,.77f,.55f}, {.55f,.75f,1.f}, {.42f,.66f,1.f}};
    const float OriginalEnergy[] = {4.0f, 2.2f, 6.0f};
    const float SoftEnergy[] = {3.25f, 1.85f, 1.45f};
    const FLinearColor SoftTints[] = {{1.f,.83f,.69f}, {.72f,.83f,1.f}, {.80f,.88f,1.f}};
    // Match illumination across both sides. Neutral lighting keeps the light
    // fixed so M can isolate the material response alone.
    for (int32 S = 0; S < HarryStudio::Metal; ++S)
    {
        if (auto* Instance = Cast<UMaterialInstanceDynamic>(Meshes[2]->GetMaterial(S)))
            Instance->SetScalarParameterValue(TEXT("SoftFinish"), SoftFinish ? 1.f : 0.f);
    }
    for (int32 I = 0; I < 3; ++I)
    {
        Lights[I]->SetActorRotation(Studio ? Angles[I] : FRotator(-10,0,0));
        ULightComponent* Light = Lights[I]->GetLightComponent();
        const float Power = SoftFinish ? SoftEnergy[I] : OriginalEnergy[I];
        const FLinearColor Tint = SoftFinish ? SoftTints[I] : Tints[I];
        Light->SetIntensity(Studio ? Power : (I == 0 ? 3.5f : 0.f));
        Light->SetLightColor(Studio ? Tint : FLinearColor::White);
        Light->SetCastShadows(Studio && I == 0);
    }
}

void AComparisonHUD::Frame(double Center, double Size, double Degrees)
{
    Height = Center;
    Span = Size;
    Yaw = Degrees;
}

void AComparisonHUD::Arrange()
{
    int32 W = 0, H = 0;
    APlayerController* PC = GetOwningPlayerController();
    if (PC->GetViewTarget() != Lens.Get()) PC->SetViewTarget(Lens);
    GetOwningPlayerController()->GetViewportSize(W, H);
    const double Width = Span * (H > 0 ? double(W) / H : 16. / 9.);
    Lens->SetActorLocationAndRotation(FVector(-400, 0, Height + Span * .006), FRotator::ZeroRotator);
    Lens->GetCameraComponent()->SetOrthoWidth(float(Width));
    const int32 Left = Selection == 3 ? 1 : 0;
    for (int32 I = 0; I < 3; ++I)
    {
        const bool Visible = Selection >= 3 ? (I==Left || I==Left+1) : Selection==I;
        Meshes[I]->SetVisibility(Visible);
        Meshes[I]->SetCastShadow(Visible);
        const double Shift = Selection >= 3 ? (I - Left - .5) * Width * .5 : 0.;
        Meshes[I]->SetWorldLocationAndRotation(FVector(0, Shift, 0), FRotator(0, -Yaw, 0));
    }
}

void AComparisonHUD::Tick(float DeltaSeconds)
{
    Super::Tick(DeltaSeconds);
    if (!Ready) return;
    APlayerController* PC = GetOwningPlayerController();
    auto Press = [PC](const FKey& Key) { return PC->WasInputKeyJustPressed(Key); };
    if (Press(EKeys::Escape)) PC->ConsoleCommand(TEXT("quit"));
    if (Press(EKeys::SpaceBar)) Playing = !Playing;
    if (Press(EKeys::M)) { SoftFinish = !SoftFinish; Lighting(); }
    if (Press(EKeys::L)) { Studio = !Studio; Lighting(); }
    if (Press(EKeys::Tab)) ShowLabels = !ShowLabels;
    const int32 Before = Selection;
    if (Press(EKeys::F8)) Selection = Selection == 2 ? 1 : 2;
    if (Press(EKeys::One)) Selection = 1;
    if (Press(EKeys::Two)) Selection = 2;
    if (Press(EKeys::Three)) Selection = 3;
    if (Press(EKeys::Four)) Selection = 0;
    if (Press(EKeys::Five)) Selection = 4;
    if (Press(EKeys::R)) Frame(90, 248, -16.04);
    if (Press(EKeys::F) || Press(EKeys::B))
    {
        if (Press(EKeys::F)) Frame(153, 61, -12);
        else Frame(139, 92, 180);
    }
    float DX = 0, DY = 0;
    PC->GetInputMouseDelta(DX, DY);
    if (PC->IsInputKeyDown(EKeys::LeftMouseButton))
    {
        Yaw += DX * .52;
        Height = FMath::Clamp(Height - DY * Span / 720., -50., 240.);
    }
    if (Press(EKeys::MouseScrollUp) || Press(EKeys::MouseScrollDown))
    {
        if (Selection >= 3) Selection = Selection==3 ? 2 : 1;
        Span = FMath::Clamp(Span * (Press(EKeys::MouseScrollUp) ? .88 : 1.14), 20., 360.);
    }
    Arrange();
    const bool Skip = Press(EKeys::Left) || Press(EKeys::Right);
    if (Skip)
    {
        const int32 Count = Tracks[0].Clips.Num();
        ClipIndex = (ClipIndex + (Press(EKeys::Right) ? 1 : -1) + Count) % Count;
        Elapsed = 0;
    }
    if (Press(EKeys::Home)) { Elapsed = 0; Playing = false; }
    if (Playing) Elapsed += DeltaSeconds;
    if (Playing || Skip || Before != Selection || Press(EKeys::Home))
    {
        if (Selection == 0 || Selection == 4) Tracks[0].Pose(Meshes[0],ClipIndex,Elapsed);
        if (Selection != 0) Tracks[1].Pose(Meshes[1],ClipIndex,Elapsed);
        if (Selection == 2 || Selection == 3) UpdatePortrait();
    }
}

void AComparisonHUD::DrawHUD()
{
    Super::DrawHUD();
    if (!Ready || !ShowLabels || !Canvas) return;
    const float W = Canvas->SizeX, H = Canvas->SizeY;
    const float Scale = FMath::Min(W / 1280.f, H / 720.f);
    const FLinearColor Band(.005f,.012f,.025f,1.f), Gold(1.f,.66f,.27f), Ink(.73f,.83f,.97f);
    DrawRect(Band, 0, 0, W, 60 * Scale);
    DrawRect(Band, 0, H-63*Scale, W, 63*Scale);
    auto Caption = [&](FString Value, float X, float Y, float Size, FLinearColor Color)
    {
        UFont* Font = GEngine->GetMediumFont();
        float TW = 0, TH = 0;
        GetTextSize(Value, TW, TH, Font, Scale * Size);
        DrawText(Value, Color, X - TW * .5f, Y - TH * .5f, Font, Scale * Size);
    };
    const TCHAR* Labels[] = {TEXT("ORIGINAL PC"),TEXT("GODOT PORT"),TEXT("UE5 REMASTER")};
    const TCHAR* Details[] = {TEXT("494 points    954 triangles"),TEXT("18,449 points    36,346 triangles"),
                              TEXT("73,824 points    146,440 triangles")};
    const int32 First = Selection >= 3 ? (Selection == 3 ? 1 : 0) : Selection;
    for (int32 I = First; I <= First + (Selection >= 3 ? 1 : 0); ++I)
    {
        const float X = Selection >= 3 ? W * (.25f + .5f * (I-First)) : W * .5f;
        Caption(Labels[I],X,20*Scale,1.42f,I==2 ? Gold : Ink);
        Caption(Details[I],X,43*Scale,1.f,Ink);
    }
    FString Info = FString::Printf(TEXT("UNREAL    /    %s    /    %s    /    %s    /    %s"),
        SoftFinish ? TEXT("Soft") : TEXT("Original finish"),
        Studio ? TEXT("Studio") : TEXT("Neutral"), *Tracks[0].Clips[ClipIndex].Label,
        Playing ? TEXT("Playing") : TEXT("Paused"));
    Caption(Info, W*.5f, H-43*Scale, 1.15f, Gold);
    Caption(TEXT("1 Port    2 UE5    3 Both    F8 Swap    M Finish    L Light    F Face    B Back    Drag / Scroll    Arrows Clip    Space Pause    R Reset    Tab HUD    Esc Quit"),
        W*.5f, H-18*Scale, .96f, Ink);
}
