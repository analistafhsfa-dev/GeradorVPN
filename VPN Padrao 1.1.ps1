Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase

# ============================================================
# GERADOR DE SOLICITAÇÃO VPN
# PowerShell + WPF
# ============================================================

$ErrorActionPreference = "Stop"

# ============================================================
# FUNÇÃO - GERAR SENHA
# Formato: Fhsfa@ + 4 números + 1 caractere especial
# Exemplo: Fhsfa@5461%
# ============================================================

function New-VpnPassword {

    $Numeros = -join (1..4 | ForEach-Object {
        Get-Random -Minimum 0 -Maximum 10
    })

    $CaracteresEspeciais = @(
        "!"
        "#"
        "%"
        "$"
        "&"
        "*"
        "+"
        "="
    )

    $Especial = Get-Random -InputObject $CaracteresEspeciais

    return "Fhsfa@$Numeros$Especial"
}

# ============================================================
# FUNÇÃO - GERAR USUÁRIO
# Primeiro nome + último sobrenome
# Exemplo:
# xxxxxx
# Resultado:
# XXX.XXXXX
# ============================================================

function New-VpnUsername {
    param (
        [string]$Nome
    )

    if ([string]::IsNullOrWhiteSpace($Nome)) {
        return ""
    }

    $Nome = $Nome.Trim()

    # Divide o nome
    $Partes = $Nome -split '\s+' | Where-Object {
        -not [string]::IsNullOrWhiteSpace($_)
    }

    if ($Partes.Count -eq 1) {
        return $Partes[0].ToLower()
    }

    $PrimeiroNome = $Partes[0]
    $UltimoNome = $Partes[$Partes.Count - 1]

    return "$PrimeiroNome.$UltimoNome".ToLower()
}

# ============================================================
# FUNÇÃO - REMOVER ACENTOS
# ============================================================

function Remove-Accents {
    param (
        [string]$Texto
    )

    if ([string]::IsNullOrWhiteSpace($Texto)) {
        return ""
    }

    $Normalized = $Texto.Normalize(
        [System.Text.NormalizationForm]::FormD
    )

    $Builder = New-Object System.Text.StringBuilder

    foreach ($Char in $Normalized.ToCharArray()) {

        $UnicodeCategory = [Globalization.CharUnicodeInfo]::GetUnicodeCategory($Char)

        if ($UnicodeCategory -ne [Globalization.UnicodeCategory]::NonSpacingMark) {
            [void]$Builder.Append($Char)
        }
    }

    return $Builder.ToString().Normalize(
        [System.Text.NormalizationForm]::FormC
    )
}

# ============================================================
# FUNÇÃO - EXTRAIR CAMPO
# ============================================================

function Get-FieldValue {
    param (
        [string]$Texto,
        [string]$Campo
    )

    $Pattern = "(?im)^\s*" + [regex]::Escape($Campo) + "\s*:\s*(.+?)\s*$"

    $Match = [regex]::Match($Texto, $Pattern)

    if ($Match.Success) {
        return $Match.Groups[1].Value.Trim()
    }

    return ""
}

# ============================================================
# FUNÇÃO - PROCESSAR DADOS
# ============================================================

function Convert-InputToVpnRequest {
    param (
        [string]$Entrada
    )

    if ([string]::IsNullOrWhiteSpace($Entrada)) {
        throw "Cole os dados da solicitacao no campo de entrada."
    }

    # --------------------------------------------------------
    # CARGO
    # Procura:
    # Solicito VPN para a coordenadora do NSP
    # --------------------------------------------------------

    $Cargo = ""

    $MatchCargo = [regex]::Match(
        $Entrada,
        '(?im)^\s*Solicito\s+VPN\s+para\s+a\s+(.+?)\s*$'
    )

    if ($MatchCargo.Success) {
        $Cargo = $MatchCargo.Groups[1].Value.Trim()
    }

    # --------------------------------------------------------
    # NOME
    # --------------------------------------------------------

    $Nome = Get-FieldValue -Texto $Entrada -Campo "Nome"

    # --------------------------------------------------------
    # MATRÍCULA
    # --------------------------------------------------------

    $Matricula = Get-FieldValue -Texto $Entrada -Campo "Matricula"

    if ([string]::IsNullOrWhiteSpace($Matricula)) {
        $Matricula = Get-FieldValue -Texto $Entrada -Campo "Matricula"
    }

    # --------------------------------------------------------
    # CPF
    # --------------------------------------------------------

    $CPF = Get-FieldValue -Texto $Entrada -Campo "CPF"

    # --------------------------------------------------------
    # E-MAIL
    # Aceita email: ou e-mail:
    # --------------------------------------------------------

    $Email = Get-FieldValue -Texto $Entrada -Campo "email"

    if ([string]::IsNullOrWhiteSpace($Email)) {
        $Email = Get-FieldValue -Texto $Entrada -Campo "e-mail"
    }

    # --------------------------------------------------------
    # VALIDAÇÕES
    # --------------------------------------------------------

    $Erros = @()

    if ([string]::IsNullOrWhiteSpace($Cargo)) {
        $Erros += "Nao foi possivel identificar o cargo."
    }

    if ([string]::IsNullOrWhiteSpace($Nome)) {
        $Erros += "Nao foi possivel identificar o Nome."
    }

    if ([string]::IsNullOrWhiteSpace($CPF)) {
        $Erros += "Nao foi possivel identificar o CPF."
    }

    if ([string]::IsNullOrWhiteSpace($Email)) {
        $Erros += "Nao foi possivel identificar o e-mail."
    }

    if ($Erros.Count -gt 0) {
        throw ($Erros -join "`n")
    }

    # --------------------------------------------------------
    # GERA CREDENCIAIS
    # --------------------------------------------------------

    $Senha = New-VpnPassword

    $NomeSemAcentos = Remove-Accents $Nome

    $UsuarioVPN = New-VpnUsername $NomeSemAcentos

    # --------------------------------------------------------
    # SAUDAÇÃO
    # Primeiro nome
    # --------------------------------------------------------

    $PrimeiroNome = ($Nome -split '\s+')[0]

    # --------------------------------------------------------
    # MODELO FINAL
    # --------------------------------------------------------

    $Resultado = @"
Boa tarde, $PrimeiroNome

Seguem em anexo os 2 passo-a-passo e o link com os arquivos necessarios para instalacao da VPN.
Para baixar o arquivo de instalacao e configuracao da VPN voce vai acessar o link em que disponibilizei no Google Drive. Segue:

link:

As credenciais para acesso a VPN e para a area de trabalho remota sao:
*	VPN
              Usuario: $UsuarioVPN
              Senha: $Senha

*	Area de trabalho remota
              Usuario: fhsfaucc\
              Senha: $Senha

Cargo: $Cargo
Nome: $Nome
CPF: $CPF
OS: 
Senha: $Senha
"@

    return [PSCustomObject]@{
        Cargo       = $Cargo
        Nome        = $Nome
        Matricula   = $Matricula
        CPF         = $CPF
        Email       = $Email
        UsuarioVPN  = $UsuarioVPN
        Senha       = $Senha
        Resultado   = $Resultado
    }
}

# ============================================================
# XAML
# ============================================================

[xml]$Xaml = @"
<Window
    xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
    xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
    Title="Gerador de VPN - FHSFA"
    Width="1100"
    Height="750"
    MinWidth="900"
    MinHeight="600"
    WindowStartupLocation="CenterScreen"
    Background="#1E1E1E">

    <Grid Margin="15">

        <Grid.RowDefinitions>
            <RowDefinition Height="55"/>
            <RowDefinition Height="*"/>
            <RowDefinition Height="45"/>
        </Grid.RowDefinitions>

        <!-- CABEÇALHO -->

        <Border
            Grid.Row="0"
            Background="#252526"
            CornerRadius="8"
            Margin="0,0,0,10">

            <Grid>

                <TextBlock
                    Text="Gerador de Solicitacao VPN"
                    Foreground="White"
                    FontSize="22"
                    FontWeight="SemiBold"
                    VerticalAlignment="Center"
                    Margin="18,0"/>

                <TextBlock
                    Text="PowerShell + WPF"
                    Foreground="#999999"
                    FontSize="12"
                    HorizontalAlignment="Right"
                    VerticalAlignment="Center"
                    Margin="0,0,18,0"/>

            </Grid>

        </Border>

        <!-- ÁREA PRINCIPAL -->

        <Grid Grid.Row="1">

            <Grid.ColumnDefinitions>
                <ColumnDefinition Width="*"/>
                <ColumnDefinition Width="*"/>
            </Grid.ColumnDefinitions>

            <!-- ENTRADA -->

            <Border
                Grid.Column="0"
                Background="#252526"
                CornerRadius="8"
                Margin="0,0,5,0"
                Padding="15">

                <Grid>

                    <Grid.RowDefinitions>
                        <RowDefinition Height="35"/>
                        <RowDefinition Height="*"/>
                        <RowDefinition Height="50"/>
                    </Grid.RowDefinitions>

                    <TextBlock
                        Grid.Row="0"
                        Text="Dados recebidos"
                        Foreground="White"
                        FontSize="16"
                        FontWeight="SemiBold"/>

                    <TextBox
                        x:Name="TxtEntrada"
                        Grid.Row="1"
                        AcceptsReturn="True"
                        AcceptsTab="True"
                        TextWrapping="Wrap"
                        VerticalScrollBarVisibility="Auto"
                        HorizontalScrollBarVisibility="Disabled"
                        Background="#1E1E1E"
                        Foreground="White"
                        BorderBrush="#444444"
                        Padding="10"
                        FontSize="14"/>

                    <Button
                        x:Name="BtnGerar"
                        Grid.Row="2"
                        Content="GERAR SOLICITACAO"
                        Width="190"
                        Height="36"
                        HorizontalAlignment="Right"
                        VerticalAlignment="Center"
                        Background="#007ACC"
                        Foreground="White"
                        BorderThickness="0"
                        FontWeight="SemiBold"/>

                </Grid>

            </Border>

            <!-- RESULTADO -->

            <Border
                Grid.Column="1"
                Background="#252526"
                CornerRadius="8"
                Margin="5,0,0,0"
                Padding="15">

                <Grid>

                    <Grid.RowDefinitions>
                        <RowDefinition Height="35"/>
                        <RowDefinition Height="*"/>
                        <RowDefinition Height="50"/>
                    </Grid.RowDefinitions>

                    <TextBlock
                        Grid.Row="0"
                        Text="Resultado"
                        Foreground="White"
                        FontSize="16"
                        FontWeight="SemiBold"/>

                    <TextBox
                        x:Name="TxtResultado"
                        Grid.Row="1"
                        AcceptsReturn="True"
                        TextWrapping="Wrap"
                        VerticalScrollBarVisibility="Auto"
                        HorizontalScrollBarVisibility="Disabled"
                        IsReadOnly="True"
                        Background="#1E1E1E"
                        Foreground="#D4D4D4"
                        BorderBrush="#444444"
                        Padding="10"
                        FontSize="14"/>

                    <Button
                        x:Name="BtnCopiar"
                        Grid.Row="2"
                        Content="COPIAR RESULTADO"
                        Width="180"
                        Height="36"
                        HorizontalAlignment="Right"
                        VerticalAlignment="Center"
                        Background="#16825D"
                        Foreground="White"
                        BorderThickness="0"
                        FontWeight="SemiBold"/>

                </Grid>

            </Border>

        </Grid>

        <!-- STATUS -->

        <Border
            Grid.Row="2"
            Background="#252526"
            CornerRadius="8"
            Margin="0,10,0,0">

            <TextBlock
                x:Name="TxtStatus"
                Text="Status: Aguardando dados..."
                Foreground="#AAAAAA"
                VerticalAlignment="Center"
                Margin="15,0"/>

        </Border>

    </Grid>

</Window>
"@

# ============================================================
# CARREGAR WPF
# ============================================================

$Reader = New-Object System.Xml.XmlNodeReader $Xaml

$Window = [Windows.Markup.XamlReader]::Load($Reader)

# ============================================================
# LOCALIZAR CONTROLES
# ============================================================

$TxtEntrada = $Window.FindName("TxtEntrada")
$TxtResultado = $Window.FindName("TxtResultado")
$BtnGerar = $Window.FindName("BtnGerar")
$BtnCopiar = $Window.FindName("BtnCopiar")
$TxtStatus = $Window.FindName("TxtStatus")

# ============================================================
# BOTÃO GERAR
# ============================================================

$BtnGerar.Add_Click({

    try {

        $TxtStatus.Text = "Status: Processando..."

        $Dados = Convert-InputToVpnRequest -Entrada $TxtEntrada.Text

        $TxtResultado.Text = $Dados.Resultado

        $TxtStatus.Text = "Status: Solicitacao gerada com sucesso | Usuario: $($Dados.UsuarioVPN) | Senha: $($Dados.Senha)"

    }
    catch {

        $TxtResultado.Clear()

        $TxtStatus.Text = "Status: Erro"

        [System.Windows.MessageBox]::Show(
            $_.Exception.Message,
            "Erro",
            [System.Windows.MessageBoxButton]::OK,
            [System.Windows.MessageBoxImage]::Error
        )
    }

})

# ============================================================
# BOTÃO COPIAR
# ============================================================

$BtnCopiar.Add_Click({

    if ([string]::IsNullOrWhiteSpace($TxtResultado.Text)) {

        [System.Windows.MessageBox]::Show(
            "Nenhum resultado foi gerado.",
            "Atenção",
            [System.Windows.MessageBoxButton]::OK,
            [System.Windows.MessageBoxImage]::Warning
        )

        return
    }

    try {

        [System.Windows.Clipboard]::SetText($TxtResultado.Text)

        $TxtStatus.Text = "Status: Resultado copiado para a área de transferência."

    }
    catch {

        [System.Windows.MessageBox]::Show(
            "Não foi possível copiar o resultado.",
            "Erro",
            [System.Windows.MessageBoxButton]::OK,
            [System.Windows.MessageBoxImage]::Error
        )
    }

})

# ============================================================
# ATALHO CTRL + ENTER
# ============================================================

$Window.Add_KeyDown({

    param($Sender, $e)

    if (
        $e.Key -eq [System.Windows.Input.Key]::Enter -and
        $e.KeyboardDevice.Modifiers -eq [System.Windows.Input.ModifierKeys]::Control
    ) {

        $BtnGerar.RaiseEvent(
            (New-Object System.Windows.RoutedEventArgs(
                [System.Windows.Controls.Button]::ClickEvent
            ))
        )
    }

})

# ============================================================
# EXEMPLO AUTOMATICO NO CAMPO DE ENTRADA
# ============================================================

$TxtEntrada.Text = @"
Solicito VPN para "Cargo"
Nome: "Usuario"
Matricula: "Opcional"
CPF: "XXX.XXX.XXX-XX"
email: email@exemplo.com
"@

# ============================================================
# ABRIR JANELA
# ============================================================

$Window.ShowDialog() | Out-Null