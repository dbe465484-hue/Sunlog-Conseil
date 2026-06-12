<?php
/**
 * Script d'envoi d'emails pour Sunlog Conseil
 * Version simplifiée utilisant SMTP Gmail via PHPMailer
 * 
 * DÉPLOIEMENT:
 * 1. Uploadez ce fichier sur un hébergement web PHP (ex: 000webhost, InfinityFree, ou votre propre serveur)
 * 2. Installez PHPMailer: composer require phpmailer/phpmailer
 * 3. Mettez à jour l'URL dans notification_service.dart
 */

// Configuration
define('API_KEY', 'C0nse!l2025!');
define('SMTP_HOST', 'smtp.gmail.com');
define('SMTP_PORT', 587);
define('SMTP_USERNAME', 'rimbelabadia1234@gmail.com');
define('SMTP_PASSWORD', 'gvbcjcrenidpueqo');  // Mot de passe d'application Gmail
define('FROM_EMAIL', 'rimbelabadia1234@gmail.com');
define('FROM_NAME', 'Sunlog Conseil');

// Headers CORS
header('Access-Control-Allow-Origin: *');
header('Access-Control-Allow-Methods: POST, OPTIONS');
header('Access-Control-Allow-Headers: Content-Type');
header('Content-Type: application/json; charset=utf-8');

// Répondre aux requêtes OPTIONS (preflight CORS)
if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
    http_response_code(200);
    exit;
}

// Fonction de réponse JSON
function json_response($success, $message, $httpCode = 200) {
    http_response_code($httpCode);
    echo json_encode([
        'success' => $success,
        'message' => $message,
        'timestamp' => date('c')
    ], JSON_UNESCAPED_UNICODE);
    exit;
}

// Vérifier que c'est une requête POST
if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    json_response(false, 'Method not allowed. Use POST.', 405);
}

// Récupérer les paramètres
$apiKey = $_POST['api_key'] ?? '';
$to = $_POST['to'] ?? '';
$subject = $_POST['subject'] ?? '';
$text = $_POST['text'] ?? '';
$html = $_POST['html'] ?? null;

// Validation API Key
if ($apiKey !== API_KEY) {
    json_response(false, 'Invalid API key', 401);
}

// Validation des champs requis
if (empty($to) || empty($subject) || empty($text)) {
    json_response(false, 'Missing required fields: to, subject, text', 400);
}

// Validation de l'email destinataire
if (!filter_var($to, FILTER_VALIDATE_EMAIL)) {
    json_response(false, 'Invalid email address', 400);
}

// Charger PHPMailer si disponible via Composer
if (file_exists(__DIR__ . '/vendor/autoload.php')) {
    require_once __DIR__ . '/vendor/autoload.php';
    
    use PHPMailer\PHPMailer\PHPMailer;
    use PHPMailer\PHPMailer\SMTP;
    use PHPMailer\PHPMailer\Exception;
    
    $mail = new PHPMailer(true);
    
    try {
        // Configuration SMTP
        $mail->isSMTP();
        $mail->Host = SMTP_HOST;
        $mail->SMTPAuth = true;
        $mail->Username = SMTP_USERNAME;
        $mail->Password = SMTP_PASSWORD;
        $mail->SMTPSecure = PHPMailer::ENCRYPTION_STARTTLS;
        $mail->Port = SMTP_PORT;
        $mail->CharSet = 'UTF-8';
        
        // Destinataires
        $mail->setFrom(FROM_EMAIL, FROM_NAME);
        $mail->addAddress($to);
        
        // Contenu
        $mail->Subject = $subject;
        $mail->Body = $html ?: $text;
        $mail->AltBody = $text;
        
        if ($html) {
            $mail->isHTML(true);
        }
        
        // Envoyer
        $mail->send();
        json_response(true, 'Email sent successfully');
        
    } catch (Exception $e) {
        json_response(false, "Email sending failed: {$mail->ErrorInfo}", 500);
    }
    
} else {
    // Fallback: utiliser mail() natif de PHP
    $headers = "From: " . FROM_NAME . " <" . FROM_EMAIL . ">\r\n";
    $headers .= "Reply-To: " . FROM_EMAIL . "\r\n";
    $headers .= "X-Mailer: PHP/" . phpversion() . "\r\n";
    $headers .= "MIME-Version: 1.0\r\n";
    
    if ($html) {
        $headers .= "Content-Type: text/html; charset=UTF-8\r\n";
        $message = $html;
    } else {
        $headers .= "Content-Type: text/plain; charset=UTF-8\r\n";
        $message = $text;
    }
    
    if (mail($to, $subject, $message, $headers)) {
        json_response(true, 'Email sent successfully (using PHP mail)');
    } else {
        json_response(false, 'Failed to send email', 500);
    }
}
?>
