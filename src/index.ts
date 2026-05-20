import express from 'express';
import { createClient } from 'redis';
import { exec } from 'child_process';
import crypto from 'crypto';
import fs from 'fs';
import path from 'path';

const app = express();
app.use(express.json());

const redis = createClient({ url: process.env.REDIS_URL || 'redis://localhost:6379' });
redis.connect().catch(console.error);

app.post('/execute', async (req, res) => {
    const { language, code } = req.body;
    if (!['python', 'nodejs'].includes(language)) {
        return res.status(400).json({ error: 'Unsupported language' });
    }

    const cacheKey = `${language}:${Buffer.from(code).toString('base64')}`;
    const cachedResult = await redis.get(cacheKey);
    if (cachedResult) {
        return res.json({ source: 'cache', ...JSON.parse(cachedResult) });
    }

    const ext = language === 'python' ? 'py' : 'js';
    const filename = `${crypto.randomUUID()}.${ext}`;
    const localTempPath = path.join(__dirname, '../temp', filename);
    fs.writeFileSync(localTempPath, code);

    const hostTempDir = process.env.HOST_TEMP_DIR || path.join(process.cwd(), '../temp');
    const executable = language === 'python' ? 'python' : 'node';
    const image = `sandbox-${language}:latest`; 

    const dockerCmd = `docker run --rm --memory="256m" --cpus="0.5" -v ${hostTempDir}:/app/temp:ro -u nonroot ${image} ${executable} /app/temp/${filename}`;

    exec(dockerCmd, async (error, stdout, stderr) => {
        
        if (fs.existsSync(localTempPath)) fs.unlinkSync(localTempPath);

        const response = {
            output: stdout,
            error: stderr || (error ? error.message : null),
        };

        await redis.setEx(cacheKey, 3600, JSON.stringify(response));
        res.json({ source: 'execution', ...response });
    });
});

const PORT = process.env.PORT || 3000;
app.listen(PORT, () => console.log(`API running on port ${PORT}`));