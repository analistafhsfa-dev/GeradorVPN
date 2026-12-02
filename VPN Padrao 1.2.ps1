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
#
# Formato:
# Fhsfa@ + 4 números + 1 caractere especial
#
# Exemplo:
# Fhsfa@5461%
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
# FUNÇÃO - GERAR USUÁRIO VPN
#
# Primeiro nome + último sobrenome
#
# Exemplo:
# João da Silva
#
# Resultado:
# joao.silva
# ============================================================

function New-VpnUsername {

    param (
        [string]$Nome
    )

    if ([string]::IsNullOrWhiteSpace($Nome)) {
        return ""
    }

    $Nome = $Nome.Trim()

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
#
# Aceita:
#
# Nome: João Silva
# Nome: "João Silva"
#
# As aspas são removidas automaticamente.
# ============================================================

function Get-FieldValue {

    param (
        [string]$Texto,
        [string]$Campo
    )

    $Pattern = "(?im)^\s*" +
               [regex]::Escape($Campo) +
               "\s*:\s*(.+?)\s*$"

    $Match = [regex]::Match(
        $Texto,
        $Pattern
    )

    if ($Match.Success) {

        $Valor = $Match.Groups[1].Value.Trim()

        # Remove aspas simples ou duplas
        $Valor = $Valor.Trim('"').Trim("'")

        return $Valor.Trim()
    }

    return ""
}


# ============================================================
# FUNÇÃO - VALIDAR MATRÍCULA
#
# Matrícula:
# - Opcional
# - Somente números
# - Máximo 5 dígitos
#
# Exemplos válidos:
# 123
# 12345
#
# Exemplos inválidos:
# 123456
# 12A45
# 123-45
# ============================================================

function Format-Matricula {

    param (
        [string]$Matricula
    )

    if ([string]::IsNullOrWhiteSpace($Matricula)) {

        return ""
    }

    $Matricula = $Matricula.Trim()

    # Somente números
    if ($Matricula -notmatch '^\d+$') {

        throw "A matricula deve conter somente numeros."
    }

    # Máximo 5 números
    if ($Matricula.Length -gt 5) {

        throw "A matricula deve possuir no maximo 5 numeros."
    }

    return $Matricula
}


# ============================================================
# FUNÇÃO - FORMATAR CPF
#
# Aceita:
#
# 12345678900
#
# ou
#
# 123.456.789-00
#
# Resultado:
#
# 123.456.789-00
# ============================================================

function Format-CPF {

    param (
        [string]$CPF
    )

    if ([string]::IsNullOrWhiteSpace($CPF)) {

        return ""
    }

    # Remove máscara e qualquer caractere que não seja número
    $CPF = $CPF -replace '[^0-9]', ''

    # CPF precisa possuir 11 números
    if ($CPF.Length -ne 11) {

        throw "O CPF deve possuir exatamente 11 numeros."
    }

    return "{0}.{1}.{2}-{3}" -f `
        $CPF.Substring(0, 3), `
        $CPF.Substring(3, 3), `
        $CPF.Substring(6, 3), `
        $CPF.Substring(9, 2)
}


# ============================================================
# FUNÇÃO - FORMATAR NOME
#
# Permite:
# - Letras
# - Letras acentuadas
# - Espaços
#
# Não permite:
# - Números
# - Caracteres especiais
#
# IMPORTANTE:
# Utiliza \p{L} para aceitar letras Unicode.
# ============================================================

function Format-Nome {

    param (
        [string]$Nome
    )

    if ([string]::IsNullOrWhiteSpace($Nome)) {

        return ""
    }

    $Nome = $Nome.Trim()

    # Remove espaços duplicados
    $Nome = $Nome -replace '\s+', ' '

    return $Nome
}


# ============================================================
# FUNÇÃO - VALIDAR NOME
#
# Somente letras Unicode e espaços.
#
# Exemplos válidos:
#
# João Silva
# José Carlos
# André Luiz
# Márcio Oliveira
#
# Exemplos inválidos:
#
# João123
# João@Silva
# João-Silva
# ============================================================

function Test-Nome {

    param (
        [string]$Nome
    )

    if ([string]::IsNullOrWhiteSpace($Nome)) {

        return $false
    }

    # \p{L} = qualquer letra Unicode
    # Permite um ou mais espaços entre nomes
    return ($Nome -match '^\p{L}+(?:\s+\p{L}+)*$')
}


# ============================================================
# FUNÇÃO - SAUDAÇÃO
#
# 07:00 até 11:59 = Bom dia
# 12:00 até 18:59 = Boa tarde
# 19:00 até 06:59 = Boa tarde
#
# A avaliação ocorre no momento em que a solicitação
# é gerada.
# ============================================================

function Get-Saudacao {

    $Hora = (Get-Date).Hour

    if ($Hora -ge 7 -and $Hora -lt 12) {

        return "Bom dia"
    }

    return "Boa tarde"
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


    # ========================================================
    # CARGO
    # ========================================================

    $Cargo = ""

    $MatchCargo = [regex]::Match(
        $Entrada,
        '(?im)^\s*Solicito\s+VPN\s+para\s+a\s+(.+?)\s*$'
    )

    if ($MatchCargo.Success) {

        $Cargo = $MatchCargo.Groups[1].Value.Trim()

        # Remove aspas
        $Cargo = $Cargo.Trim('"').Trim("'").Trim()
    }


    # ========================================================
    # NOME
    # ========================================================

    $Nome = Get-FieldValue `
        -Texto $Entrada `
        -Campo "Nome"

    if (-not [string]::IsNullOrWhiteSpace($Nome)) {

        $Nome = Format-Nome $Nome
    }


    # ========================================================
    # MATRÍCULA
    # ========================================================

    $Matricula = Get-FieldValue `
        -Texto $Entrada `
        -Campo "Matricula"

    if (-not [string]::IsNullOrWhiteSpace($Matricula)) {

        $Matricula = Format-Matricula $Matricula
    }


    # ========================================================
    # CPF
    # ========================================================

    $CPF = Get-FieldValue `
        -Texto $Entrada `
        -Campo "CPF"

    if (-not [string]::IsNullOrWhiteSpace($CPF)) {

        $CPF = Format-CPF $CPF
    }


    # ========================================================
    # E-MAIL
    #
    # Aceita:
    #
    # email:
    # e-mail:
    # ========================================================

    $Email = Get-FieldValue `
        -Texto $Entrada `
        -Campo "email"

    if ([string]::IsNullOrWhiteSpace($Email)) {

        $Email = Get-FieldValue `
            -Texto $Entrada `
            -Campo "e-mail"
    }


    # ========================================================
    # VALIDAÇÕES
    # ========================================================

    $Erros = @()


    # --------------------------------------------------------
    # CARGO
    # --------------------------------------------------------

    if ([string]::IsNullOrWhiteSpace($Cargo)) {

        $Erros += "Nao foi possivel identificar o cargo."
    }


    # --------------------------------------------------------
    # NOME
    # --------------------------------------------------------

    if ([string]::IsNullOrWhiteSpace($Nome)) {

        $Erros += "Nao foi possivel identificar o Nome."
    }
    else {

        if (-not (Test-Nome $Nome)) {

            $Erros += "O Nome deve conter somente letras e espacos."
        }
    }


    # --------------------------------------------------------
    # CPF
    # --------------------------------------------------------

    if ([string]::IsNullOrWhiteSpace($CPF)) {

        $Erros += "Nao foi possivel identificar o CPF."
    }
    elseif ($CPF -notmatch '^\d{3}\.\d{3}\.\d{3}-\d{2}$') {

        $Erros += "O CPF deve possuir exatamente 11 numeros."
    }


    # --------------------------------------------------------
    # E-MAIL
    # --------------------------------------------------------

    if ([string]::IsNullOrWhiteSpace($Email)) {

        $Erros += "Nao foi possivel identificar o e-mail."
    }


    # --------------------------------------------------------
    # MOSTRAR ERROS
    # --------------------------------------------------------

    if ($Erros.Count -gt 0) {

        throw ($Erros -join "`n")
    }


    # ========================================================
    # GERAR CREDENCIAIS
    # ========================================================

    $Senha = New-VpnPassword

    $NomeSemAcentos = Remove-Accents $Nome

    $UsuarioVPN = New-VpnUsername $NomeSemAcentos


    # ========================================================
    # PRIMEIRO NOME
    # ========================================================

    $PrimeiroNome = ($Nome -split '\s+')[0]


    # ========================================================
    # SAUDAÇÃO
    # ========================================================

    $Saudacao = Get-Saudacao


    # ========================================================
    # MODELO FINAL
    # ========================================================

    $Resultado = @"
$Saudacao, $PrimeiroNome

Seguem em anexo os 2 passo-a-passo e o link com os arquivos necessarios para instalacao da VPN.
Para baixar o arquivo de instalacao e configuracao da VPN voce vai acessar o link em que disponibilizei no Google Drive. Segue:

link:

As credenciais para acesso a VPN e para a area de trabalho remota sao:

* VPN
              Usuario: $UsuarioVPN
              Senha: $Senha

* Area de trabalho remota
              Usuario: fhsfaucc\
              Senha: $Senha

Cargo: $Cargo
Nome: $Nome
CPF: $CPF
OS:
Senha: $Senha
"@


    # ========================================================
    # RETORNAR OBJETO
    # ========================================================

    return [PSCustomObject]@{

        Cargo      = $Cargo
        Nome       = $Nome
        Matricula  = $Matricula
        CPF        = $CPF
        Email      = $Email
        UsuarioVPN = $UsuarioVPN
        Senha      = $Senha
        Resultado  = $Resultado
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


        <!-- =================================================
             CABEÇALHO
             ================================================= -->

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
                    Text="Criado por Guilherme"
                    Foreground="#999999"
                    FontSize="12"
                    HorizontalAlignment="Right"
                    VerticalAlignment="Center"
                    Margin="0,0,18,0"/>

            </Grid>

        </Border>


        <!-- =================================================
             ÁREA PRINCIPAL
             ================================================= -->

        <Grid Grid.Row="1">

            <Grid.ColumnDefinitions>

                <ColumnDefinition Width="*"/>

                <ColumnDefinition Width="*"/>

            </Grid.ColumnDefinitions>


            <!-- =================================================
                 ENTRADA
                 ================================================= -->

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


            <!-- =================================================
                 RESULTADO
                 ================================================= -->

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


        <!-- =================================================
             STATUS
             ================================================= -->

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


        # ----------------------------------------------------
        # PROCESSAR DADOS
        # ----------------------------------------------------

        $Dados = Convert-InputToVpnRequest `
            -Entrada $TxtEntrada.Text


        # ----------------------------------------------------
        # MOSTRAR RESULTADO
        # ----------------------------------------------------

        $TxtResultado.Text = $Dados.Resultado


        # ----------------------------------------------------
        # STATUS
        # ----------------------------------------------------

        $TxtStatus.Text = "Status: Solicitacao gerada com sucesso | Usuario: $($Dados.UsuarioVPN) | Senha: $($Dados.Senha)"

    }
    catch {

        # ----------------------------------------------------
        # LIMPAR RESULTADO
        # ----------------------------------------------------

        $TxtResultado.Clear()


        # ----------------------------------------------------
        # STATUS
        # ----------------------------------------------------

        $TxtStatus.Text = "Status: Erro"


        # ----------------------------------------------------
        # MOSTRAR ERRO
        # ----------------------------------------------------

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
            "Atencao",
            [System.Windows.MessageBoxButton]::OK,
            [System.Windows.MessageBoxImage]::Warning
        )

        return
    }


    try {

        [System.Windows.Clipboard]::SetText(
            $TxtResultado.Text
        )

        $TxtStatus.Text = "Status: Resultado copiado para a area de transferencia."

    }
    catch {

        [System.Windows.MessageBox]::Show(
            "Nao foi possivel copiar o resultado.",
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

    param(
        $Sender,
        $e
    )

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
# EXEMPLO AUTOMÁTICO NO CAMPO DE ENTRADA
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
